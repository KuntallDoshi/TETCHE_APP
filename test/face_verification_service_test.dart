import 'dart:math';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:tetche/services/face_verification_service.dart';
import 'package:tetche/services/tetche_api.dart';

void main() {
  const lab = 'https://labs.tirthcodes.dev/face-verification';
  const mobileEndpoint = 'https://api.example.com/mobile/face/verify';
  final smallPng = img.encodePng(img.Image(width: 16, height: 16));

  test('setup rejects the demo, API documentation, and health URLs', () {
    final urls = {
      '': 'is missing',
      '$lab/health': 'only checks server status',
      '$lab/docs#/default/verify_faces_ui_ui_verify_post': 'documentation link',
      '$lab/openapi.json': 'documentation link',
      '$lab/ui/verify/': 'only its web interface',
      '$lab': 'provider’s HTTPS match endpoint',
      'http://api.example.com/mobile/face/verify': 'valid HTTPS endpoint',
      'http://127.0.0.1:8787/face/verify': 'valid HTTPS endpoint',
    };
    for (final entry in urls.entries) {
      expect(
        FaceVerificationService(endpoint: entry.key).configurationIssue,
        contains(entry.value),
        reason: entry.key,
      );
    }
    expect(
      FaceVerificationService(endpoint: mobileEndpoint).configurationIssue,
      isNull,
    );
  });

  test('the default provider requires a key before uploading photos', () async {
    final dio = Dio();
    addTearDown(dio.close);
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (_, _) =>
            fail('An unconfigured provider must not receive photos.'),
      ),
    );
    final service = FaceVerificationService(
      dio: dio,
      debugApiKey: '',
      firebaseIdToken: () async =>
          fail('The provider must not receive Firebase tokens.'),
    );

    expect(service.configurationIssue, contains('TETCHE_DEBUG_FACE_API_KEY'));
    await expectLater(
      service.verify(
        selfie: smallPng,
        profilePhoto: smallPng,
        cancelToken: CancelToken(),
      ),
      throwsA(isA<FaceVerificationException>()),
    );
  });

  test('an explicit Tetche relay receives the Firebase bearer token', () async {
    final dio = Dio();
    addTearDown(dio.close);
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (request, handler) {
          expect(request.uri.toString(), '${TetcheApi.baseUrl}/v1/face/verify');
          expect(request.headers['Authorization'], 'Bearer test-token');
          expect(request.followRedirects, isFalse);
          handler.resolve(
            Response(requestOptions: request, data: {'is_same_person': true}),
          );
        },
      ),
    );
    final service = FaceVerificationService(
      dio: dio,
      endpoint: '${TetcheApi.baseUrl}/v1/face/verify',
      firebaseIdToken: () async => 'test-token',
    );

    expect(
      await service.verify(
        selfie: smallPng,
        profilePhoto: smallPng,
        cancelToken: CancelToken(),
      ),
      isTrue,
    );
  });

  test('an invalid setup stops before the photos can be uploaded', () async {
    final dio = Dio();
    addTearDown(dio.close);
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (_, _) => fail('The health URL must never receive photos'),
      ),
    );
    final service = FaceVerificationService(dio: dio, endpoint: '$lab/health');
    await expectLater(
      service.verify(
        selfie: Uint8List(1),
        profilePhoto: Uint8List(1),
        cancelToken: CancelToken(),
      ),
      throwsA(isA<FaceVerificationException>()),
    );
  });

  test('developer key is sent only to the provider over HTTPS', () async {
    final dio = Dio();
    addTearDown(dio.close);
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (request, handler) {
          expect(request.uri.toString(), '$lab/verify');
          expect(request.headers['X-API-Key'], 'fake-key');
          expect(request.headers.containsKey('Authorization'), isFalse);
          expect(request.followRedirects, isFalse);
          handler.resolve(
            Response(
              requestOptions: request,
              statusCode: 200,
              data: {'is_same_person': true},
            ),
          );
        },
      ),
    );
    final service = FaceVerificationService(
      dio: dio,
      debugApiKey: 'export API_KEY="fake-key"',
      firebaseIdToken: () async =>
          fail('Never send Firebase tokens to the provider.'),
    );
    expect(
      await service.verify(
        selfie: smallPng,
        profilePhoto: smallPng,
        cancelToken: CancelToken(),
      ),
      isTrue,
    );
  });

  test('sends the documented multipart fields and reads the verdict', () async {
    final dio = Dio();
    addTearDown(dio.close);
    var verdict = false;
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (request, handler) {
          expect(request.method, 'POST');
          expect(request.uri.toString(), mobileEndpoint);
          expect(request.headers.containsKey('Authorization'), isFalse);
          final body = request.data as FormData;
          expect(body.files.map((part) => part.key), ['image1', 'image2']);
          expect(
            body.files.map((part) => part.value.contentType.toString()),
            everyElement('image/jpeg'),
          );
          handler.resolve(
            Response(
              requestOptions: request,
              statusCode: 200,
              data: {'is_same_person': verdict},
            ),
          );
        },
      ),
    );
    final service = FaceVerificationService(
      dio: dio,
      endpoint: mobileEndpoint,
      firebaseIdToken: () async =>
          fail('A different origin must not receive a token.'),
    );
    Future<bool> verify() => service.verify(
      selfie: smallPng,
      profilePhoto: smallPng,
      cancelToken: CancelToken(),
    );

    expect(await verify(), isFalse);
    verdict = true;
    expect(await verify(), isTrue);
  });

  test(
    'compresses a large pair and retries a 413 with smaller JPEGs',
    () async {
      final random = Random(17);
      final pixels = Uint8List(1280 * 960 * 3);
      for (var i = 0; i < pixels.length; i++) {
        pixels[i] = random.nextInt(256);
      }
      final photo = img.encodePng(
        img.Image.fromBytes(
          width: 1280,
          height: 960,
          bytes: pixels.buffer,
          numChannels: 3,
        ),
      );
      expect(photo.lengthInBytes, greaterThan(1400000));
      final dio = Dio();
      addTearDown(dio.close);
      final uploadSizes = <int>[];
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (request, handler) {
            final form = request.data as FormData;
            uploadSizes.add(form.length);
            if (uploadSizes.length == 1) {
              handler.reject(
                DioException.badResponse(
                  statusCode: 413,
                  requestOptions: request,
                  response: Response(requestOptions: request, statusCode: 413),
                ),
              );
            } else {
              handler.resolve(
                Response(
                  requestOptions: request,
                  statusCode: 200,
                  data: {'is_same_person': true},
                ),
              );
            }
          },
        ),
      );
      final service = FaceVerificationService(
        dio: dio,
        endpoint: mobileEndpoint,
      );
      expect(
        await service.verify(
          selfie: photo,
          profilePhoto: photo,
          cancelToken: CancelToken(),
        ),
        isTrue,
      );
      expect(uploadSizes, hasLength(2));
      expect(uploadSizes.first, lessThan(650000));
      expect(uploadSizes.last, lessThan(290000));
      expect(uploadSizes.last, lessThan(uploadSizes.first));
    },
  );

  test('prints shareable multipart diagnostics for an API rejection', () async {
    final lines = <String>[];
    final previousPrinter = debugPrint;
    debugPrint = (message, {wrapWidth}) => lines.add(message ?? '');
    addTearDown(() => debugPrint = previousPrinter);

    final dio = Dio();
    addTearDown(dio.close);
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (request, handler) => handler.reject(
          DioException.badResponse(
            statusCode: 422,
            requestOptions: request,
            response: Response(
              requestOptions: request,
              statusCode: 422,
              data: {'detail': 'private provider output'},
            ),
          ),
        ),
      ),
    );
    final service = FaceVerificationService(
      dio: dio,
      endpoint: '$mobileEndpoint?secret=private-query',
    );

    await expectLater(
      service.verify(
        selfie: smallPng,
        profilePhoto: smallPng,
        cancelToken: CancelToken(),
      ),
      throwsA(isA<FaceVerificationException>()),
    );
    expect(lines, hasLength(2));
    expect(lines.first, contains('multipart/form-data'));
    expect(lines.first, contains('"image1"'));
    expect(lines.first, contains('"filename":"profile.jpg"'));
    expect(lines.last, contains('HTTP 422'));
    expect(lines.last, contains('"detail":"[omitted]"'));
    expect(lines.join(), isNot(contains('private')));
  });
}
