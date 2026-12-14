const upstreamUrl = 'https://labs.tirthcodes.dev/face-verification/verify';
const maxUploadBytes = 20_010_000;

function sendJson(response, status, payload) {
  if (response.destroyed) return;
  response.writeHead(status, {
    'content-type': 'application/json',
    'cache-control': 'no-store',
  });
  response.end(JSON.stringify(payload));
}

async function forwardVerification(request, response, apiKey) {
  const contentType = request.headers['content-type'];
  if (!contentType?.toLowerCase().startsWith('multipart/form-data;')) {
    sendJson(response, 415, { detail: 'Send both photos as multipart form data.' });
    return;
  }
  const length = Number(request.headers['content-length']);
  if (!Number.isSafeInteger(length) || length <= 0) {
    sendJson(response, 411, { detail: 'Send a bounded upload with Content-Length.' });
    return;
  }
  if (length > maxUploadBytes) {
    sendJson(response, 413, { detail: 'The photos are too large.' });
    return;
  }

  const cancellation = new AbortController();
  response.once('close', () => cancellation.abort());
  try {
    const upstream = await fetch(upstreamUrl, {
      method: 'POST',
      headers: {
        'content-type': contentType,
        'content-length': String(length),
        'x-api-key': apiKey,
      },
      body: request,
      duplex: 'half',
      redirect: 'error',
      signal: AbortSignal.any([cancellation.signal, AbortSignal.timeout(40_000)]),
    });
    if (!upstream.ok) {
      await upstream.body?.cancel();
      const status = [400, 413, 415, 422, 429].includes(upstream.status)
        ? upstream.status
        : 502;
      sendJson(response, status, { detail: 'The face verifier declined the upload.' });
      return;
    }
    const result = await upstream.json();
    if (typeof result?.is_same_person !== 'boolean') {
      sendJson(response, 502, { detail: 'The verifier returned an invalid response.' });
      return;
    }
    sendJson(response, 200, { is_same_person: result.is_same_person });
  } catch {
    sendJson(response, 502, { detail: 'Could not reach the face verifier.' });
  }
}

export function createFaceVerificationHandler({
  providerApiKey,
  verifyFirebaseIdToken,
}) {
  const apiKey = providerApiKey?.trim();
  if (!apiKey || typeof verifyFirebaseIdToken !== 'function') {
    throw new Error('Configure the provider key and Firebase token verifier.');
  }

  return async (request, response) => {
    if (request.method !== 'POST') {
      response.setHeader('allow', 'POST');
      sendJson(response, 405, { detail: 'Use POST to submit photos.' });
      return;
    }

    const authorization = request.headers.authorization;
    const token = typeof authorization === 'string'
      ? /^Bearer (\S+)$/i.exec(authorization)?.[1]
      : null;
    try {
      const claims = token ? await verifyFirebaseIdToken(token) : null;
      if (!claims?.uid) throw new Error('Missing verified Firebase user.');
    } catch {
      sendJson(response, 401, { detail: 'Sign in to verify your photos.' });
      return;
    }

    await forwardVerification(request, response, apiKey);
  };
}
