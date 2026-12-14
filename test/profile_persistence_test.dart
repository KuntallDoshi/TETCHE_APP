import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tetche/models/app_state.dart';
import 'package:tetche/services/cache_service.dart';
import 'package:tetche/services/tetche_api.dart';

const _uploadAuthorization = {
  'cloudName': 'fixture',
  'uploadUrl': 'https://api.cloudinary.com/v1_1/fixture/image/upload',
  'apiKey': 'upload-key',
  'signature': 'upload-signature',
  'publicId': 'avatars/fixture',
  'maxBytes': 10485760,
  'params': {
    'timestamp': 2000000000,
    'folder': 'avatars',
    'public_id': 'fixture',
    'type': 'upload',
    'allowed_formats': 'jpg,jpeg,png,webp,heic',
    'overwrite': 'false',
  },
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('avatar upload sends a signed JPEG and keeps its delivery URL', () async {
    final http = Dio(BaseOptions(baseUrl: TetcheApi.baseUrl));
    final uploads = Dio();
    addTearDown(http.close);
    addTearDown(uploads.close);
    http.interceptors.add(
      InterceptorsWrapper(
        onRequest: (request, handler) {
          expect(request.path, '/v1/media/sign');
          expect(request.method, 'POST');
          expect(request.contentType, Headers.jsonContentType);
          expect(request.headers['Accept'], Headers.jsonContentType);
          expect(request.data, {'purpose': 'avatar'});
          expect(request.headers['Authorization'], 'Bearer firebase-fixture');
          handler.resolve(
            Response(
              requestOptions: request,
              statusCode: 200,
              data: _uploadAuthorization,
            ),
          );
        },
      ),
    );
    uploads.interceptors.add(
      InterceptorsWrapper(
        onRequest: (request, handler) {
          final form = request.data as FormData;
          expect(request.headers.containsKey('Authorization'), isFalse);
          expect(request.followRedirects, isFalse);
          expect(Map.fromEntries(form.fields), {
            'signature': 'upload-signature',
            'api_key': 'upload-key',
            'timestamp': '2000000000',
            'folder': 'avatars',
            'public_id': 'fixture',
            'type': 'upload',
            'allowed_formats': 'jpg,jpeg,png,webp,heic',
            'overwrite': 'false',
          });
          expect(form.files.single.key, 'file');
          expect(form.files.single.value.filename, 'photo.jpg');
          expect(form.files.single.value.contentType.toString(), 'image/jpeg');
          handler.resolve(
            Response(
              requestOptions: request,
              statusCode: 200,
              data: {
                'public_id': 'avatars/fixture',
                'secure_url':
                    'https://res.cloudinary.com/fixture/image/upload/avatar.jpg',
              },
            ),
          );
        },
      ),
    );
    final api = TetcheApi(
      () async => 'firebase-fixture',
      http: http,
      uploads: uploads,
    );
    final result = await api.uploadMedia(
      Uint8List.fromList([0xff, 0xd8, 0xff]),
      purpose: 'avatar',
    );
    expect(result.publicId, 'avatars/fixture');
    expect(
      result.url,
      'https://res.cloudinary.com/fixture/image/upload/avatar.jpg',
    );
  });

  test('upload failures report safe Cloudinary reason codes', () async {
    final http = Dio(BaseOptions(baseUrl: TetcheApi.baseUrl));
    final uploads = Dio();
    addTearDown(http.close);
    addTearDown(uploads.close);
    final previousDebugPrint = debugPrint;
    final logs = <String?>[];
    debugPrint = (message, {wrapWidth}) => logs.add(message);
    addTearDown(() => debugPrint = previousDebugPrint);
    http.interceptors.add(
      InterceptorsWrapper(
        onRequest: (request, handler) => handler.resolve(
          Response(requestOptions: request, data: _uploadAuthorization),
        ),
      ),
    );
    final api = TetcheApi(
      () async => 'firebase-fixture',
      http: http,
      uploads: uploads,
    );
    for (final (status, body, header, reason, message) in [
      (
        401,
        {
          'error': {
            'message':
                'Invalid Signature upload-signature. String to sign - '
                'public_id=avatars/fixture&upload_preset=avatar',
          },
        },
        null,
        'upload-signature',
        'The photo service could not verify Tetche’s upload signature.',
      ),
      (
        403,
        null,
        'Upload preset must be whitelisted for unsigned uploads',
        'upload-preset',
        'Tetche’s photo upload setting was rejected. Try again later.',
      ),
      (
        403,
        null,
        null,
        'upload-forbidden',
        'The photo service denied this upload. Try again later.',
      ),
    ]) {
      uploads.interceptors.clear();
      uploads.interceptors.add(
        InterceptorsWrapper(
          onRequest: (request, handler) => handler.reject(
            DioException.badResponse(
              statusCode: status,
              requestOptions: request,
              response: Response(
                requestOptions: request,
                statusCode: status,
                data: body,
                headers: Headers.fromMap({
                  if (header != null) 'x-cld-error': [header],
                }),
              ),
            ),
          ),
        ),
      );
      await expectLater(
        api.uploadMedia(
          Uint8List.fromList([0xff, 0xd8, 0xff]),
          purpose: 'avatar',
        ),
        throwsA(
          isA<TetcheApiException>()
              .having((error) => error.status, 'status', status)
              .having((error) => error.message, 'message', message),
        ),
      );
      expect(
        logs.removeLast(),
        '[MediaUpload] Cloudinary $status reason=$reason',
      );
    }
  });

  test(
    'the confirmed profile cache is per account and excludes sign-in data',
    () async {
      SharedPreferences.setMockInitialValues({});
      final cache = CacheService();
      await cache.writeLiveProfile('uid-one', (
        accountId: 'account-one',
        avatarUrl: 'https://example.com/avatar.jpg',
        state: const AppState(
          firstName: 'Test',
          onboardingComplete: true,
          visible: false,
          phone: 'phone-fixture',
          otp: 'otp-fixture',
          profilePhotoId: 'photo-file-fixture',
          chatMessages: {
            'chat': ['chat-fixture'],
          },
        ),
      ));
      expect(await cache.readLiveProfile('uid-two'), isNull);
      final profile = await cache.readLiveProfile('uid-one');
      expect(profile?.state.firstName, 'Test');
      expect(profile?.state.onboardingComplete, isTrue);
      expect(profile?.state.visible, isFalse);
      final preferences = await SharedPreferences.getInstance();
      final serialized = jsonEncode(
        preferences.getKeys().map(preferences.get).toList(),
      );
      for (final secret in [
        'phone-fixture',
        'otp-fixture',
        'photo-file-fixture',
        'chat-fixture',
      ]) {
        expect(serialized, isNot(contains(secret)));
      }
      await cache.clearLiveProfile();
      expect(await cache.readLiveProfile('uid-one'), isNull);
    },
  );
}
