import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show compute, debugPrint, kDebugMode;
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:tetche/services/tetche_api.dart';

class FaceVerificationException implements Exception {
  const FaceVerificationException(this.message);

  final String message;
}

class FaceVerificationService {
  static const baseUrl = 'https://labs.tirthcodes.dev';
  static const _matchUrl = '$baseUrl/face-verification/verify';
  static final _providerEndpoint = Uri.parse(_matchUrl);
  static const _uploadSizes = [
    (side: 1280, quality: 88, maxPhotoBytes: 320000),
    (side: 900, quality: 82, maxPhotoBytes: 140000),
  ];

  FaceVerificationService({
    Dio? dio,
    String? endpoint,
    Future<String?> Function()? firebaseIdToken,
    String debugApiKey = const String.fromEnvironment('TETCHE_DEBUG_FACE_API_KEY'),
  }) : _dio =
           dio ??
           Dio(
             BaseOptions(
               connectTimeout: const Duration(seconds: 12),
               sendTimeout: const Duration(seconds: 30),
               receiveTimeout: const Duration(seconds: 45),
               followRedirects: false,
             ),
           ),
       _configuredDebugKey = kDebugMode ? debugApiKey.trim() : '',
       _firebaseIdToken = firebaseIdToken,
       _endpoint = Uri.tryParse(
         (endpoint ??
                 const String.fromEnvironment(
                   'TETCHE_FACE_VERIFICATION_URL',
                   defaultValue: _matchUrl,
                 ))
             .trim(),
       );

  final Dio _dio;
  final String _configuredDebugKey;
  final Future<String?> Function()? _firebaseIdToken;
  final Uri? _endpoint;

  String? get configurationIssue {
    final endpoint = _endpoint;
    if (endpoint != null && endpoint.toString().isEmpty) {
      return 'TETCHE_FACE_VERIFICATION_URL is missing. Set it to Tetche’s mobile verification POST URL.';
    }
    if (endpoint == null ||
        endpoint.scheme != 'https' ||
        endpoint.host.isEmpty ||
        endpoint.userInfo.isNotEmpty) {
      return 'The face verification URL must be a valid HTTPS endpoint.';
    }
    final path = endpoint.path.replaceFirst(RegExp(r'/+$'), '');
    final lastSegment = path.split('/').last;
    if (lastSegment == 'health') {
      return 'The health URL only checks server status. Set the mobile verification POST URL.';
    }
    if (const {'docs', 'redoc', 'openapi.json'}.contains(lastSegment) ||
        endpoint.hasFragment) {
      return 'Set the mobile verification POST URL instead of the Swagger documentation link.';
    }
    if (endpoint.host == _providerEndpoint.host) {
      if (path == '/face-verification/ui/verify') {
        return 'The lab’s UI endpoint accepts only its web interface. Use the provider match endpoint.';
      }
      if (endpoint != _providerEndpoint) {
        return 'Use the face provider’s HTTPS match endpoint.';
      }
      if (_configuredDebugKey.isEmpty) {
        return kDebugMode
            ? 'Start Flutter with --dart-define-from-file=.tetche-face.local.json to load TETCHE_DEBUG_FACE_API_KEY.'
            : 'Face verification requires an authenticated mobile endpoint.';
      }
    }
    if (path.isEmpty) {
      return 'The face verification URL must include the mobile verification endpoint path.';
    }
    return null;
  }

  Future<String> _verificationToken() async {
    try {
      final token = await _firebaseIdToken?.call();
      if (token != null && token.isNotEmpty) return token;
    } on Exception {
      throw const FaceVerificationException(
        'Could not confirm your Tetche session. Try again.',
      );
    }
    throw const FaceVerificationException(
      'Sign in to Tetche to verify your profile photo.',
    );
  }

  // Decode the first frame and strip metadata from the selected profile photo.
  // The matching request makes its own compressed copies.
  static Future<Uint8List> preparePhoto(XFile file) async {
    const maxSourceBytes = 30 * 1024 * 1024;
    try {
      final length = await file.length();
      if (length == 0 || length > maxSourceBytes) {
        throw const FaceVerificationException('Choose a smaller, clear photo.');
      }
      final buffer = await ui.ImmutableBuffer.fromUint8List(
        await file.readAsBytes(),
      );
      const longestSide = 1440;
      final codec = await ui.instantiateImageCodecWithSize(
        buffer,
        getTargetSize: (width, height) {
          if (width <= longestSide && height <= longestSide) {
            return const ui.TargetImageSize();
          }
          return width >= height
              ? const ui.TargetImageSize(width: longestSide)
              : const ui.TargetImageSize(height: longestSide);
        },
      );
      try {
        final frame = await codec.getNextFrame();
        try {
          final png = await frame.image.toByteData(
            format: ui.ImageByteFormat.png,
          );
          if (png == null || png.lengthInBytes > 10000000) {
            throw const FaceVerificationException(
              'Choose a smaller, clear photo.',
            );
          }
          return png.buffer.asUint8List(png.offsetInBytes, png.lengthInBytes);
        } finally {
          frame.image.dispose();
        }
      } finally {
        codec.dispose();
      }
    } on FaceVerificationException {
      rethrow;
    } on Exception {
      throw const FaceVerificationException(
        'This photo could not be opened. Try taking a new photo or choosing a JPEG or PNG.',
      );
    }
  }

  static Future<Uint8List> prepareAvatarUpload(Uint8List photo) async {
    try {
      return await compute(
        (Uint8List bytes) =>
            _encodePhoto(bytes, side: 1280, quality: 90, maxBytes: 640000),
        photo,
      );
    } on Exception {
      throw const TetcheApiException(
        'Could not prepare your profile photo for upload.',
      );
    }
  }

  Future<bool> verify({
    required Uint8List selfie,
    required Uint8List profilePhoto,
    required CancelToken cancelToken,
  }) async {
    final Uri endpoint;
    final Map<String, String> headers;
    final issue = configurationIssue;
    if (issue != null) {
      if (kDebugMode) {
        debugPrint('[FaceVerification] $issue');
      }
      throw const FaceVerificationException(
        'Photo matching is unavailable in this app configuration.',
      );
    }
    endpoint = _endpoint!;
    if (endpoint == _providerEndpoint) {
      var key = _configuredDebugKey
          .trim()
          .replaceFirst(RegExp(r'^(?:export\s+)?API_KEY\s*=\s*'), '')
          .trim();
      if (key.length >= 2 &&
          ((key.startsWith('"') && key.endsWith('"')) ||
              (key.startsWith("'") && key.endsWith("'")))) {
        key = key.substring(1, key.length - 1).trim();
      }
      if (!RegExp(r'^[!-~]{1,4096}$').hasMatch(key)) {
        throw const FaceVerificationException(
          'Photo matching is unavailable in this app configuration.',
        );
      }
      headers = {'X-API-Key': key};
    } else {
      headers = endpoint.origin == Uri.parse(TetcheApi.baseUrl).origin
          ? {'Authorization': 'Bearer ${await _verificationToken()}'}
          : const {};
    }
    for (final (attempt, size) in _uploadSizes.indexed) {
      if (cancelToken.isCancelled) throw cancelToken.cancelError!;
      final form = await _prepareUpload(selfie, profilePhoto, size);
      if (cancelToken.isCancelled) throw cancelToken.cancelError!;
      try {
        return await _sendMatch(endpoint, form, headers, cancelToken);
      } on DioException catch (error) {
        if (CancelToken.isCancel(error)) rethrow;
        final status = error.response?.statusCode;
        if (status == 413 && attempt < _uploadSizes.length - 1) continue;
        throw FaceVerificationException(switch (status) {
          400 || 415 || 422 =>
            'The verifier could not use those photos. Use one clear face in each image.',
          413 =>
            'The face verifier rejected the compressed upload. Try again later.',
          401 || 403 when endpoint == _providerEndpoint =>
            'The photo service could not authorize this match.',
          401 ||
          403 => 'Tetche could not authorize face verification. Sign in again.',
          404 ||
          405 => 'Face verification is unavailable on the server right now.',
          429 => 'Too many attempts. Wait a moment, then try again.',
          _ =>
            'Could not reach face verification. Check your connection and try again.',
        });
      }
    }
    throw StateError('No face verification upload size was configured.');
  }

  Future<FormData> _prepareUpload(
    Uint8List selfie,
    Uint8List profilePhoto,
    ({int side, int quality, int maxPhotoBytes}) size,
  ) async {
    try {
      final (selfieJpeg, profileJpeg) = await compute(_encodeMatchPhotos, (
        selfie: selfie,
        profile: profilePhoto,
        side: size.side,
        quality: size.quality,
        maxPhotoBytes: size.maxPhotoBytes,
      ));
      return FormData.fromMap({
        'image1': MultipartFile.fromBytes(
          selfieJpeg,
          filename: 'selfie.jpg',
          contentType: DioMediaType('image', 'jpeg'),
        ),
        'image2': MultipartFile.fromBytes(
          profileJpeg,
          filename: 'profile.jpg',
          contentType: DioMediaType('image', 'jpeg'),
        ),
      });
    } on Exception {
      throw const FaceVerificationException(
        'Could not prepare the photos for matching. Retake the selfie or choose another photo.',
      );
    }
  }

  Future<bool> _sendMatch(
    Uri endpoint,
    FormData form,
    Map<String, String> headers,
    CancelToken cancelToken,
  ) async {
    final timer = kDebugMode ? (Stopwatch()..start()) : null;
    if (kDebugMode) {
      final fields = {
        for (final part in form.files)
          part.key: {
            'filename': part.value.filename,
            'contentType': part.value.contentType.toString(),
            'bytes': part.value.length,
          },
      };
      final auth = headers.containsKey('X-API-Key')
          ? 'provider-key'
          : headers.containsKey('Authorization')
          ? 'firebase'
          : 'none';
      debugPrint(
        '[FaceVerification] POST ${endpoint.origin}${endpoint.path} '
        'auth=$auth multipart/form-data body=${jsonEncode(fields)}',
      );
    }
    try {
      final response = await _dio.postUri<Object?>(
        endpoint,
        data: form,
        cancelToken: cancelToken,
        options: Options(followRedirects: false, headers: headers),
      );
      if (kDebugMode) _logResponse(response, timer!);
      final verdict = response.data;
      if (verdict is Map && verdict['is_same_person'] is bool) {
        return verdict['is_same_person'] as bool;
      }
      throw const FaceVerificationException(
        'The verifier returned an unexpected response. Please try again.',
      );
    } on DioException catch (error) {
      if (kDebugMode) {
        _logResponse(error.response, timer!, errorType: error.type);
      }
      rethrow;
    }
  }

  static void _logResponse(
    Response<Object?>? response,
    Stopwatch timer, {
    DioExceptionType? errorType,
  }) {
    final elapsed = '${timer.elapsedMilliseconds}ms';
    if (response == null) {
      debugPrint(
        '[FaceVerification] No response (${errorType?.name}, $elapsed)',
      );
      return;
    }
    final data = response.data;
    final summary = <String, Object?>{};
    if (data is Map) {
      if (data['is_same_person'] case final bool matches) {
        summary['is_same_person'] = matches;
      }
      for (final field in ['confidence', 'cosine_similarity']) {
        if (data[field] case final num score when score.isFinite) {
          summary[field] = score;
        }
      }
      if (data['ai_check'] case final Map aiCheck) {
        summary['ai_check'] = {
          for (final field in [
            'image1_ai_probability',
            'image2_ai_probability',
          ])
            if (aiCheck[field] case final num score when score.isFinite)
              field: score,
        };
      }
      if (data['detail'] case final Object detail) {
        const relayMessages = {
          'Send both photos as multipart form data.',
          'Send a bounded upload with Content-Length.',
          'The photos are too large.',
          'The face verifier declined the upload.',
          'The verifier returned an invalid response.',
          'Could not reach the face verifier.',
          'A verification is already running.',
        };
        summary['detail'] = relayMessages.contains(detail)
            ? detail
            : '[omitted]';
      }
    }
    debugPrint(
      '[FaceVerification] HTTP ${response.statusCode} ($elapsed) '
      'body=${summary.isEmpty ? '[no verification fields]' : jsonEncode(summary)}',
    );
  }
}

(Uint8List, Uint8List) _encodeMatchPhotos(
  ({
    Uint8List selfie,
    Uint8List profile,
    int side,
    int quality,
    int maxPhotoBytes,
  })
  upload,
) {
  Uint8List encode(Uint8List bytes) => _encodePhoto(
    bytes,
    side: upload.side,
    quality: upload.quality,
    maxBytes: upload.maxPhotoBytes,
  );

  return (encode(upload.selfie), encode(upload.profile));
}

Uint8List _encodePhoto(
  Uint8List bytes, {
  required int side,
  required int quality,
  required int maxBytes,
}) {
  final decoded = img.decodeImage(bytes, frame: 0);
  if (decoded == null) throw const FormatException('Invalid photo.');
  final photo = img.bakeOrientation(decoded)..exif = img.ExifData();
  for (final maxSide in [side, side * 3 ~/ 4, side ~/ 2]) {
    final landscape = photo.width >= photo.height;
    final longest = landscape ? photo.width : photo.height;
    final resized = longest <= maxSide
        ? photo
        : img.copyResize(
            photo,
            width: landscape ? maxSide : null,
            height: landscape ? null : maxSide,
            interpolation: img.Interpolation.average,
          );
    for (final preset in [quality, quality - 12]) {
      final jpeg = img.encodeJpg(
        resized,
        quality: preset,
        chroma: img.JpegChroma.yuv420,
      );
      if (jpeg.lengthInBytes <= maxBytes) return jpeg;
    }
  }
  throw const FormatException('Photo exceeds the upload size.');
}
