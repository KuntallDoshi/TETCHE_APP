import 'dart:async';
import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:tetche/services/tetche_api.dart';

class FirebaseSession {
  Future<FirebaseAuth>? _opening;
  String? _verificationId;
  int? _resendToken;
  String? _phone;
  String? _verifiedUid;

  Future<FirebaseAuth> open() async {
    final pending = _opening ??= _initialize();
    try {
      return await pending;
    } catch (_) {
      if (identical(pending, _opening)) _opening = null;
      rethrow;
    }
  }

  Future<FirebaseAuth> _initialize() async {
    if (Firebase.apps.isEmpty) {
      const projectId = String.fromEnvironment('TETCHE_FIREBASE_PROJECT_ID');
      const senderId = String.fromEnvironment('TETCHE_FIREBASE_SENDER_ID');
      final apiKey = Platform.isIOS
          ? const String.fromEnvironment('TETCHE_FIREBASE_IOS_API_KEY')
          : const String.fromEnvironment('TETCHE_FIREBASE_ANDROID_API_KEY');
      final appId = Platform.isIOS
          ? const String.fromEnvironment('TETCHE_FIREBASE_IOS_APP_ID')
          : const String.fromEnvironment('TETCHE_FIREBASE_ANDROID_APP_ID');
      try {
        await Firebase.initializeApp(
          options:
              [projectId, senderId, apiKey, appId].every((v) => v.isNotEmpty)
              ? FirebaseOptions(
                  apiKey: apiKey,
                  appId: appId,
                  messagingSenderId: senderId,
                  projectId: projectId,
                  iosBundleId: Platform.isIOS
                      ? const String.fromEnvironment(
                          'TETCHE_FIREBASE_IOS_BUNDLE_ID',
                          defaultValue: 'com.tetche.tetche',
                        )
                      : null,
                )
              : null,
        );
      } on Exception {
        throw const TetcheApiException(
          'Phone sign-in is unavailable. Check the Firebase app configuration.',
        );
      }
    }
    return FirebaseAuth.instance;
  }

  Future<String?> token() async => (await open()).currentUser?.getIdToken();

  Future<String> phoneProof(String phone) async {
    final auth = await open();
    final user = auth.currentUser;
    if (user == null || user.phoneNumber != phone) {
      throw const TetcheApiException('Verify this phone number first.');
    }
    final String? idToken;
    try {
      idToken = await user.getIdToken();
    } on Exception {
      throw const TetcheApiException(
        'Could not get phone verification from Firebase. Try again.',
      );
    }
    if (idToken == null ||
        idToken.isEmpty ||
        auth.currentUser?.uid != user.uid) {
      throw const TetcheApiException('Verify this phone number again.');
    }
    return idToken;
  }

  Future<bool> sendCode(String phone) async {
    final auth = await open();
    final resendToken = _phone == phone ? _resendToken : null;
    _phone = phone;
    _verificationId = null;
    _resendToken = null;
    _verifiedUid = null;
    final result = Completer<bool>();
    var active = true;
    var completing = false;
    try {
      unawaited(
        auth
            .verifyPhoneNumber(
              phoneNumber: phone,
              forceResendingToken: resendToken,
              verificationFailed: (error) {
                if (active && !result.isCompleted) result.completeError(error);
              },
              codeSent: (id, token) {
                if (!active || result.isCompleted) return;
                _verificationId = id;
                _resendToken = token;
                if (!completing) result.complete(false);
              },
              verificationCompleted: (credential) async {
                if (!active || result.isCompleted || completing) return;
                completing = true;
                try {
                  final user = (await auth.signInWithCredential(
                    credential,
                  )).user;
                  if (active && !result.isCompleted) {
                    _rememberUser(user, phone);
                    result.complete(true);
                  }
                } on Exception catch (error) {
                  if (!result.isCompleted) {
                    if (_verificationId != null) {
                      result.complete(false);
                    } else {
                      result.completeError(error);
                    }
                  }
                }
              },
              codeAutoRetrievalTimeout: (id) {
                if (!active || result.isCompleted) return;
                _verificationId = id;
                if (!completing) result.complete(false);
              },
            )
            .catchError((Object error, StackTrace stack) {
              if (active && !result.isCompleted) {
                result.completeError(error, stack);
              }
            }),
      );
      return await result.future.timeout(const Duration(seconds: 90));
    } on FirebaseAuthException catch (error) {
      throw _authError(error);
    } on TimeoutException {
      throw const TetcheApiException('Code delivery timed out. Try again.');
    } on Exception {
      throw const TetcheApiException('Could not send your code. Try again.');
    } finally {
      active = false;
    }
  }

  Future<void> verify(String phone, String code) async {
    final auth = await open();
    if (_phone != phone) {
      throw const TetcheApiException('Request a code for this phone number.');
    }
    final user = auth.currentUser;
    if (user != null && user.uid == _verifiedUid && user.phoneNumber == phone) {
      return;
    }
    final id = _verificationId;
    if (id == null) {
      throw const TetcheApiException('Request a new verification code first.');
    }
    try {
      final credentials = await auth.signInWithCredential(
        PhoneAuthProvider.credential(verificationId: id, smsCode: code),
      );
      _rememberUser(credentials.user, phone);
      _verificationId = null;
    } on FirebaseAuthException catch (error) {
      throw _authError(error);
    }
  }

  void _rememberUser(User? user, String phone) {
    if (user == null || user.phoneNumber != phone) {
      throw const TetcheApiException(
        'Firebase could not confirm this phone number.',
      );
    }
    _verifiedUid = user.uid;
  }

  Future<void> signOut() async {
    await (await open()).signOut();
    _verificationId = null;
    _resendToken = null;
    _phone = null;
    _verifiedUid = null;
  }

  TetcheApiException _authError(FirebaseAuthException error) =>
      TetcheApiException(switch (error.code) {
        'invalid-verification-code' => 'That code is incorrect. Try again.',
        'session-expired' => 'That code expired. Request a new one.',
        'invalid-phone-number' => 'Enter a valid mobile number.',
        'too-many-requests' ||
        'quota-exceeded' => 'Too many requests. Try again later.',
        'network-request-failed' => 'Check your connection and try again.',
        _ => 'Could not verify your phone number. Try again.',
      });
}
