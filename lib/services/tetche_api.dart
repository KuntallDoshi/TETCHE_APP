import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show debugPrint, kDebugMode;

class TetcheApiException implements Exception {
  const TetcheApiException(
    this.message, {
    this.status,
    this.unavailable = false,
    this.photoAlreadyOpened = false,
  });
  final String message;
  final int? status;
  final bool unavailable;
  final bool photoAlreadyOpened;
}

typedef UploadedImage = ({String publicId, String? url});

class TetcheApi {
  TetcheApi(this._token, {Dio? http, Dio? uploads})
    : _http = http ?? Dio(BaseOptions(baseUrl: baseUrl)),
      _uploads = uploads ?? Dio();

  static const baseUrl = 'https://api-staging.tetche.com';

  final Future<String?> Function() _token;
  final Dio _http;
  final Dio _uploads;
  final _cache = <String, (DateTime, Object?)>{};
  int _revision = 0;

  Future<Object?> request(
    String method,
    String path, {
    Object? body,
    Map<String, dynamic>? query,
    bool cached = false,
  }) => _request(method, path, body: body, query: query, cached: cached);

  Future<Object?> establishSession(String firebaseIdToken) =>
      _request('POST', '/v1/auth/session', verifiedToken: firebaseIdToken);

  Future<Object?> _request(
    String method,
    String path, {
    Object? body,
    Map<String, dynamic>? query,
    bool cached = false,
    String? verifiedToken,
  }) async {
    final uri = Uri.parse(path);
    if (uri.hasAuthority ||
        uri.hasScheme ||
        uri.hasFragment ||
        !uri.path.startsWith('/v1/') ||
        uri.pathSegments.contains('admin')) {
      throw ArgumentError.value(path, 'path');
    }
    String? token;
    try {
      token = (verifiedToken ?? await _token())?.trim();
    } on Exception {
      throw const TetcheApiException(
        'Could not verify your session. Try again.',
      );
    }
    if (token == null || token.isEmpty) {
      throw const TetcheApiException('Sign in to continue.');
    }
    final key = uri.replace(queryParameters: query).toString();
    final entry = _cache[key];
    if (cached &&
        method == 'GET' &&
        entry != null &&
        entry.$1.isAfter(DateTime.now())) {
      return entry.$2;
    }
    final revision = _revision;
    final traceProfileSave =
        kDebugMode &&
        const {
          ('PATCH', '/v1/me'),
          ('POST', '/v1/media/sign'),
          ('PUT', '/v1/me/avatar'),
        }.contains((method, path));
    try {
      final response = await _http.request<Object?>(
        path,
        data: body,
        queryParameters: query,
        options: Options(
          method: method,
          headers: {
            'Authorization': 'Bearer $token',
            'Accept': Headers.jsonContentType,
          },
          contentType: body is Map || body is List
              ? Headers.jsonContentType
              : null,
          followRedirects: false,
          connectTimeout: const Duration(seconds: 12),
          receiveTimeout: const Duration(seconds: 20),
        ),
      );
      if (traceProfileSave) {
        debugPrint('[ProfileSave] $method $path HTTP ${response.statusCode}');
      }
      if (method != 'GET') clearCache();
      if (cached && method == 'GET' && revision == _revision) {
        final now = DateTime.now();
        _cache.removeWhere((_, entry) => !entry.$1.isAfter(now));
        if (_cache.length < 100) {
          _cache[key] = (now.add(const Duration(seconds: 30)), response.data);
        }
      }
      return response.data;
    } on DioException catch (error) {
      final status = error.response?.statusCode;
      final photoAlreadyOpened =
          method == 'POST' &&
          RegExp(r'^/v1/chats/[^/]+/messages/[^/]+/view$').hasMatch(path) &&
          _photoAlreadyOpened(status, error.response?.data);
      if (traceProfileSave) {
        debugPrint(
          '[ProfileSave] $method $path ${status == null ? error.type.name : 'HTTP $status'}',
        );
      }
      throw TetcheApiException(
        switch (status) {
          401 => 'Your session could not be verified. Sign in again.',
          403 => 'You don’t have access to this yet.',
          404 => 'This item is no longer available.',
          409 => 'This item has already changed. Refresh and try again.',
          422 ||
          400 => 'Tetche could not accept these details. Check and try again.',
          429 => 'Too many requests. Try again later.',
          _ => 'Could not reach Tetche. Try again in a moment.',
        },
        status: status,
        photoAlreadyOpened: photoAlreadyOpened,
        unavailable:
            (status != null && status >= 500) ||
            const {
              DioExceptionType.connectionError,
              DioExceptionType.connectionTimeout,
              DioExceptionType.sendTimeout,
              DioExceptionType.receiveTimeout,
            }.contains(error.type),
      );
    }
  }

  static bool _photoAlreadyOpened(int? status, Object? data) {
    if (status == 410) return true;
    if (status == null || status < 400 || status >= 500) return false;
    final values = data is Map
        ? [data['code'], data['message'], data['error'], data['detail']]
        : [data];
    for (final value in values) {
      if (value is Map && _photoAlreadyOpened(status, value)) return true;
      if (value is! String) continue;
      final reason = value.toLowerCase().replaceAll(RegExp(r'[_-]+'), ' ');
      if (RegExp(
        r'\balready (viewed|opened|consumed|seen)\b',
      ).hasMatch(reason)) {
        return true;
      }
    }
    return false;
  }

  void clearCache() {
    _revision++;
    _cache.clear();
  }

  Future<String> uploadImage(
    Uint8List bytes, {
    required String purpose,
  }) async => (await uploadMedia(bytes, purpose: purpose)).publicId;

  Future<UploadedImage> uploadMedia(
    Uint8List bytes, {
    required String purpose,
  }) async {
    final result = object(
      await request('POST', '/v1/media/sign', body: {'purpose': purpose}),
    );
    final rawUrl = result['uploadUrl'];
    final uri = rawUrl is String ? Uri.tryParse(rawUrl) : null;
    final params = result['params'];
    final signature = result['signature'];
    final key = result['apiKey'] ?? result['api_key'];
    final expectedPublicId = result['publicId'];
    final maxBytes = result['maxBytes'];
    if (uri == null ||
        uri.scheme != 'https' ||
        !const {
          'api.cloudinary.com',
          'api-eu.cloudinary.com',
          'api-ap.cloudinary.com',
        }.contains(uri.host) ||
        uri.userInfo.isNotEmpty ||
        uri.hasPort ||
        uri.hasQuery ||
        uri.hasFragment ||
        !RegExp(
          r'^/v1_1/[a-zA-Z0-9_-]+/(image|auto)/upload$',
        ).hasMatch(uri.path) ||
        params is! Map<String, dynamic> ||
        signature is! String ||
        signature.isEmpty ||
        key is! String ||
        key.isEmpty) {
      throw const TetcheApiException(
        'Tetche returned an invalid upload signature.',
      );
    }
    if (maxBytes is int && bytes.lengthInBytes > maxBytes) {
      throw const TetcheApiException(
        'This photo exceeds the upload size allowed by Tetche.',
      );
    }
    final fields = <String, String>{'signature': signature, 'api_key': key};
    for (final entry in params.entries) {
      if (const {'file', 'api_key', 'signature'}.contains(entry.key)) continue;
      final value = entry.value;
      if (value is String || value is num || value is bool) {
        fields[entry.key] = value.toString();
      } else if (value is List &&
          value.every(
            (item) => item is String || item is num || item is bool,
          )) {
        fields[entry.key] = value.join(',');
      } else if (value != null) {
        throw const TetcheApiException(
          'Tetche returned unsupported photo upload parameters.',
        );
      }
    }
    final timestamp = fields['timestamp'] ?? result['timestamp']?.toString();
    if (timestamp == null || int.tryParse(timestamp) == null) {
      throw const TetcheApiException(
        'Tetche returned an incomplete photo upload signature.',
      );
    }
    fields['timestamp'] = timestamp;
    final kind = _imageKind(bytes);
    try {
      final response = await _uploads.postUri<Object?>(
        uri,
        data: FormData.fromMap({
          ...fields,
          'file': MultipartFile.fromBytes(
            bytes,
            filename: kind == null
                ? 'photo'
                : 'photo.${kind == 'jpeg' ? 'jpg' : kind}',
            contentType: kind == null ? null : DioMediaType('image', kind),
          ),
        }),
        options: Options(
          followRedirects: false,
          connectTimeout: const Duration(seconds: 12),
          sendTimeout: const Duration(seconds: 35),
          receiveTimeout: const Duration(seconds: 25),
        ),
      );
      final media = object(response.data);
      final publicId = media['public_id'] ?? media['publicId'];
      if (publicId is String && publicId.isNotEmpty) {
        // The signer supplies the full ID for registration. Its multipart
        // public_id can be just the filename when folder is signed separately.
        if (expectedPublicId is String &&
            expectedPublicId.isNotEmpty &&
            publicId != expectedPublicId) {
          throw const TetcheApiException(
            'The uploaded photo ID differs from the ID Tetche signed.',
          );
        }
        if (kDebugMode && purpose == 'avatar') {
          debugPrint(
            '[MediaUpload] Cloudinary avatar HTTP ${response.statusCode}',
          );
        }
        return (
          publicId: publicId,
          url: photoUrl(media['secure_url'] ?? media['url']),
        );
      }
      throw const TetcheApiException('The photo upload returned no image ID.');
    } on DioException catch (error) {
      final response = error.response;
      final status = response?.statusCode;
      final rejection = switch (status) {
        400 || 401 || 403 => _uploadRejection(response!),
        _ => null,
      };
      if (kDebugMode) {
        final reason = rejection == null ? '' : ' reason=${rejection.code}';
        debugPrint(
          '[MediaUpload] Cloudinary ${status ?? error.type.name}$reason',
        );
      }
      throw TetcheApiException(
        rejection?.message ??
            switch (status) {
              413 => 'The photo service rejected the upload size.',
              415 => 'The photo service rejected this image format.',
              429 => 'The photo service is busy. Try again in a moment.',
              _ =>
                'Could not upload your photo. Check your connection and try again.',
            },
        status: status,
      );
    }
  }

  static ({String code, String message}) _uploadRejection(
    Response<Object?> response,
  ) {
    final body = response.data;
    final error = body is Map ? body['error'] : null;
    final message = error is Map ? error['message'] : null;
    final details = [
      if (message is String) message,
      ...?response.headers['x-cld-error'],
    ].join('\n').toLowerCase();

    // Cloudinary can include the signed fields in its error text.
    // Only return fixed messages and reason codes.
    return switch (details) {
      final value
          when value.contains('invalid signature') ||
              value.contains('missing signature') =>
        (
          code: 'upload-signature',
          message:
              'The photo service could not verify Tetche’s upload signature.',
        ),
      final value
          when value.contains('stale request') ||
              value.contains('invalid timestamp') ||
              value.contains('expired timestamp') =>
        (
          code: 'upload-timestamp',
          message:
              'The photo upload authorization expired or is invalid. Try again.',
        ),
      final value
          when value.contains('upload preset') ||
              value.contains('upload_preset') =>
        (
          code: 'upload-preset',
          message:
              'Tetche’s photo upload setting was rejected. Try again later.',
        ),
      final value
          when value.contains('api key') ||
              value.contains('api_key') ||
              value.contains('cloud name') ||
              value.contains('cloud_name') =>
        (
          code: 'cloud-credentials',
          message: 'The photo service could not authorize Tetche’s upload.',
        ),
      _ => switch (response.statusCode) {
        403 => (
          code: 'upload-forbidden',
          message: 'The photo service denied this upload. Try again later.',
        ),
        401 => (
          code: 'upload-unauthorized',
          message: 'The photo service could not authorize Tetche’s upload.',
        ),
        _ => (
          code: 'upload-rejected',
          message: 'The photo service rejected this upload. Try again.',
        ),
      },
    };
  }

  static String? _imageKind(Uint8List bytes) {
    if (bytes.length >= 3 &&
        bytes[0] == 0xff &&
        bytes[1] == 0xd8 &&
        bytes[2] == 0xff) {
      return 'jpeg';
    }
    if (bytes.length >= 8 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4e &&
        bytes[3] == 0x47) {
      return 'png';
    }
    return null;
  }

  static Map<String, dynamic> object(Object? value, {String? key}) {
    if (value is Map<String, dynamic>) {
      final data = value['data'] ?? value;
      if (data is Map<String, dynamic>) {
        final nested = key == null ? null : data[key];
        if (nested is Map<String, dynamic>) return nested;
        return data;
      }
    }
    throw const TetcheApiException('Tetche returned an unexpected response.');
  }

  static List<Map<String, dynamic>> entries(Object? value, String key) {
    final data = value is Map<String, dynamic> ? value['data'] ?? value : value;
    final list = data is Map<String, dynamic>
        ? data[key] ?? data['items']
        : data;
    if (list is List && list.every((item) => item is Map<String, dynamic>)) {
      return list.cast<Map<String, dynamic>>();
    }
    throw const TetcheApiException('Tetche returned an unexpected list.');
  }

  static String id(Map<String, dynamic> item) {
    final value = item['id'] ?? item['_id'] ?? item['userId'];
    if (value is String && RegExp(r'^[a-fA-F0-9]{24}$').hasMatch(value)) {
      return value;
    }
    throw const TetcheApiException('Tetche returned an invalid item ID.');
  }

  static String? photoUrl(Object? value) {
    if (value is Map<String, dynamic>) {
      value = value['url'] ?? value['secureUrl'] ?? value['secure_url'];
    }
    final url = value is String ? Uri.tryParse(value) : null;
    return url != null &&
            url.scheme == 'https' &&
            url.host.isNotEmpty &&
            url.userInfo.isEmpty
        ? url.toString()
        : null;
  }
}
