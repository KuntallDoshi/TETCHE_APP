import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show AppLifecycleState, WidgetsBinding;
import 'package:geolocator/geolocator.dart';
import 'package:tetche/models/app_state.dart';
import 'package:tetche/models/guided_selfie.dart';
import 'package:tetche/models/person.dart';
import 'package:tetche/models/social_data.dart';
import 'package:tetche/services/cache_service.dart';
import 'package:tetche/services/device_notifications.dart';
import 'package:tetche/services/face_verification_service.dart';
import 'package:tetche/services/firebase_session.dart';
import 'package:tetche/services/profile_photo_store.dart';
import 'package:tetche/services/social_repository.dart';
import 'package:tetche/services/tetche_api.dart';

enum OtpRequestStatus { sent, blocked }

class AppController extends ChangeNotifier {
  AppController(
    this._cache, {
    FaceVerificationService? faceVerifier,
    this.session,
  }) : _faceVerifier =
           faceVerifier ??
           FaceVerificationService(firebaseIdToken: session?.token);

  final CacheService _cache;
  final FaceVerificationService _faceVerifier;
  final _photoStore = const ProfilePhotoStore();
  final FirebaseSession? session;
  late final TetcheApi? api = session == null
      ? null
      : TetcheApi(session!.token);
  late final SocialRepository? social = api == null
      ? null
      : SocialRepository(api!, () => accountId, _cache);
  late final DeviceNotifications? _notifications = api == null
      ? null
      : DeviceNotifications(api!, () {
          api!.clearCache();
          notificationsRevision++;
          _set(_state.copyWith(hasUnreadNotifications: true));
        });
  bool get isLive => session != null;
  bool authBusy = false;
  bool _visibilityBusy = false;
  bool nearbyBusy = false;
  bool nearbyLoaded = false;
  int notificationsRevision = 0;
  String? nearbyError;
  String? accountId;
  String? _firebaseUid;
  Future<void> _profileCacheWrite = Future.value();
  String? avatarUrl;
  String? _savedDob;
  ({String? uid, String name, String dob, String gender, String bio})?
  _savedSignupDetails;
  UploadedImage? _uploadedAvatar;
  List<Person> nearbyPeople = const [];
  Conversation? activeChat;
  DateTime? _lastLocationPing;
  bool _nearbyOptIn = false;
  GuidedSelfie? _selfie;
  Uint8List? _matchedPhoto;
  Uint8List? _savedPhoto;
  CancelToken? _verification;
  bool _finishingOnboarding = false;
  AppState _state = const AppState();
  AppState get state => _state;

  GuidedSelfie? get selfie => _selfie;
  Uint8List? get matchedPhoto => _matchedPhoto;
  Uint8List? get profilePhoto =>
      _state.registeredPhone == _state.phone ? _savedPhoto : null;

  Future<void> restore() async {
    if (isLive) return;
    final cached = await _cache.read();
    _state = cached?.copyWith(screen: AppScreen.splash) ?? const AppState();
    try {
      _savedPhoto = await _photoStore.read(_state.profilePhotoId);
    } on Exception {
      _savedPhoto = null;
    }
  }

  void _set(AppState next) {
    if (_state.screen == AppScreen.photos && next.screen != AppScreen.photos) {
      _verification?.cancel();
      _verification = null;
    }
    _state = next;
    notifyListeners();
    if (!isLive) _cache.write(next);
  }

  void go(AppScreen screen) {
    if (isLive) {
      if (_finishingOnboarding) return;
      final targetRequiresProfile = switch (screen) {
        AppScreen.explore ||
        AppScreen.profile ||
        AppScreen.connected ||
        AppScreen.requests ||
        AppScreen.chats ||
        AppScreen.chat ||
        AppScreen.me ||
        AppScreen.editProfile ||
        AppScreen.visibility => true,
        _ => false,
      };
      if (targetRequiresProfile && !_state.onboardingComplete) return;
    }
    final target = switch (screen) {
      AppScreen.photos ||
      AppScreen.vibe ||
      AppScreen.location when _selfie == null => AppScreen.selfie,
      AppScreen.vibe ||
      AppScreen.location when _matchedPhoto == null => AppScreen.photos,
      _ => screen,
    };
    _set(_state.copyWith(screen: target));
  }

  Future<void> finishSplash() async {
    if (_state.screen != AppScreen.splash) return;
    if (!isLive) return go(AppScreen.welcome);
    if (authBusy) return;
    authBusy = true;
    try {
      final auth = await session!.open();
      final user = auth.currentUser;
      final phone = user?.phoneNumber;
      if (user == null || phone == null) return go(AppScreen.welcome);
      Map<String, dynamic> profile;
      try {
        profile = _sessionProfile(await api!.request('GET', '/v1/me'));
      } on TetcheApiException catch (error) {
        if (error.status == 404) {
          profile = (await _exchangePhoneSession(phone)).profile;
        } else if (error.unavailable &&
            await _restoreCachedProfile(user.uid, phone)) {
          return;
        } else {
          rethrow;
        }
      }
      if (auth.currentUser?.uid != user.uid) return go(AppScreen.welcome);
      if (_state.screen == AppScreen.splash) {
        _applyProfile(profile, uid: user.uid, phone: phone);
      }
    } on Exception {
      go(AppScreen.welcome);
    } finally {
      authBusy = false;
      notifyListeners();
    }
  }

  Future<({String uid, Map<String, dynamic> profile})> _exchangePhoneSession(
    String phone, {
    bool fromLogin = false,
  }) async {
    final auth = await session!.open();
    final uid = auth.currentUser?.uid;
    final idToken = await session!.phoneProof(phone);
    try {
      final response = await api!.establishSession(idToken);
      if (uid == null || auth.currentUser?.uid != uid) {
        throw const TetcheApiException(
          'Sign in again to confirm your account.',
        );
      }
      final profile = _sessionProfile(response);
      if (kDebugMode &&
          fromLogin &&
          const bool.fromEnvironment(
            'TETCHE_LOG_SWAGGER_TOKEN',
            defaultValue: true,
          )) {
        debugPrint('[Swagger] Firebase ID token: $idToken');
      }
      return (uid: uid, profile: profile);
    } on TetcheApiException catch (error) {
      if (error.status == 401 || error.status == 403) {
        throw TetcheApiException(
          'Firebase verified your number, but Tetche could not confirm your account.',
          status: error.status,
        );
      }
      rethrow;
    }
  }

  Map<String, dynamic> _sessionProfile(Object? response) {
    final me = TetcheApi.object(response, key: 'me');
    final profile = switch (me['user']) {
      final Map<String, dynamic> user => {...me, ...user},
      _ => me,
    };
    TetcheApi.id(profile);
    return profile;
  }

  Future<bool> _restoreCachedProfile(String uid, String phone) async {
    final cached = await _cache.readLiveProfile(uid);
    if (cached == null ||
        !cached.state.onboardingComplete ||
        _state.screen != AppScreen.splash) {
      return false;
    }
    _firebaseUid = uid;
    accountId = cached.accountId;
    avatarUrl = cached.avatarUrl;
    final local = _localPhone(phone);
    _set(
      cached.state.copyWith(
        screen: AppScreen.explore,
        phone: local,
        registeredPhone: local,
      ),
    );
    final date = birthday;
    _savedDob = date == null ? null : _dateOnly(date);
    return true;
  }

  Future<void> _persistProfile() {
    final uid = _firebaseUid;
    final id = accountId;
    if (uid == null || id == null || !_state.onboardingComplete) {
      return Future.value();
    }
    final snapshot = (accountId: id, avatarUrl: avatarUrl, state: _state);
    return _profileCacheWrite = _profileCacheWrite.then(
      (_) => _cache.writeLiveProfile(uid, snapshot),
    );
  }

  void _applyProfile(
    Map<String, dynamic> profile, {
    required String uid,
    required String phone,
  }) {
    _savedSignupDetails = null;
    _firebaseUid = uid;
    accountId = TetcheApi.id(profile);
    final names = _text(profile['name']).trim().split(RegExp(r'\s+'));
    final dob = DateTime.tryParse(_text(profile['dob']));
    _savedDob = dob == null ? null : _dateOnly(dob);
    avatarUrl = TetcheApi.photoUrl(profile['avatarUrl'] ?? profile['avatar']);
    final avatar = profile['avatar'];
    final avatarId =
        profile['avatarPublicId'] ??
        (avatar is Map<String, dynamic> ? avatar['publicId'] : null);
    final visibility = profile['visibility'];
    final visible =
        profile['visible'] == true ||
        (visibility is Map<String, dynamic> && visibility['visible'] == true);
    final gender = switch (profile['gender']) {
      'man' => 'Man',
      'woman' => 'Woman',
      'non_binary' => 'Non-binary',
      'other' => 'Other',
      _ => '',
    };
    final complete =
        names.first.isNotEmpty &&
        dob != null &&
        gender.isNotEmpty &&
        (avatarUrl != null || _text(avatarId).isNotEmpty);
    final local = _localPhone(phone);
    _nearbyOptIn = visible;
    _set(
      AppState(
        screen: complete ? AppScreen.explore : AppScreen.about,
        phone: local,
        registeredPhone: local,
        firstName: names.first,
        lastName: names.skip(1).join(' '),
        birthDay: dob?.day.toString().padLeft(2, '0') ?? '',
        birthMonth: dob?.month.toString().padLeft(2, '0') ?? '',
        birthYear: dob?.year.toString() ?? '',
        gender: gender,
        bio: _text(profile['bio']),
        visible: visible,
        postCount: 0,
        hasUnreadNotifications: false,
        onboardingComplete: complete,
      ),
    );
    if (complete) {
      unawaited(_persistProfile());
      resumeNotifications();
    }
  }

  static String _localPhone(String phone) {
    final digits = phone.replaceAll(RegExp(r'\D'), '');
    return digits.length > 10 ? digits.substring(digits.length - 10) : digits;
  }

  static String _text(Object? value) => value is String ? value : '';
  static String _dateOnly(DateTime date) =>
      date.toIso8601String().split('T').first;

  DateTime? get birthday {
    final day = int.tryParse(_state.birthDay);
    final month = int.tryParse(_state.birthMonth);
    final year = int.tryParse(_state.birthYear);
    if (day == null || month == null || year == null || year <= 1900) {
      return null;
    }
    final date = DateTime(year, month, day);
    return date.day == day && date.month == month && date.year == year
        ? date
        : null;
  }

  bool get isAdult {
    final date = birthday;
    final now = DateTime.now();
    return date != null &&
        !DateTime(
          date.year + 18,
          date.month,
          date.day,
        ).isAfter(DateTime(now.year, now.month, now.day));
  }

  bool get birthdayLocked => isLive && _savedDob != null;

  Future<void> saveDetails({bool forSignup = false}) async {
    if (!isLive) return;
    final date = birthday;
    if (date == null || !isAdult) {
      throw const TetcheApiException('Enter a valid birthday. Tetche is 18+.');
    }
    final name = [
      _state.firstName.trim(),
      _state.lastName.trim(),
    ].where((part) => part.isNotEmpty).join(' ');
    if (_state.firstName.trim().isEmpty || name.length > 50) {
      throw const TetcheApiException(
        'Your full name must be 50 characters or fewer.',
      );
    }
    final gender = switch (_state.gender) {
      'Man' => 'man',
      'Woman' => 'woman',
      'Non-binary' => 'non_binary',
      'Other' => 'other',
      _ => throw const TetcheApiException('Select your gender.'),
    };
    final dob = _dateOnly(date);
    final details = (
      uid: _firebaseUid,
      name: name,
      dob: dob,
      gender: gender,
      bio: _state.bio.trim(),
    );
    if (forSignup && details == _savedSignupDetails) return;
    await api!.request(
      'PATCH',
      '/v1/me',
      body: {
        'name': name,
        if (_savedDob == null) 'dob': dob,
        'gender': gender,
        'bio': details.bio,
      },
    );
    _savedSignupDetails = forSignup ? details : null;
    _savedDob ??= dob;
    await _persistProfile();
  }

  Future<void> enableNotifications() async =>
      _notifications?.start(prompt: true);

  void resumeNotifications() {
    if (!_state.onboardingComplete) return;
    final notifications = _notifications;
    if (notifications != null) {
      unawaited(notifications.start().catchError((Object _) {}));
    }
  }

  void setPhone(String value) {
    final digits = value.replaceAll(RegExp(r'\D'), '');
    _set(
      _state.copyWith(
        phone: digits.length > 10 ? digits.substring(0, 10) : digits,
      ),
    );
  }

  void setOtp(String value) {
    final digits = value.replaceAll(RegExp(r'\D'), '');
    _set(
      _state.copyWith(otp: digits.length > 6 ? digits.substring(0, 6) : digits),
    );
  }

  void setName({String? first, String? last}) =>
      _set(_state.copyWith(firstName: first, lastName: last));
  void setBirthday({String? day, String? month, String? year}) =>
      _set(_state.copyWith(birthDay: day, birthMonth: month, birthYear: year));
  void setGender(String value) => _set(_state.copyWith(gender: value));
  void setBio(String value) => _set(_state.copyWith(bio: value));
  void setRecoveryEmail(String value) =>
      _set(_state.copyWith(recoveryEmail: value.trim()));
  void setSelfie(GuidedSelfie capture) {
    if (_state.screen != AppScreen.selfie) return;
    _selfie = capture;
    _matchedPhoto = null;
    _uploadedAvatar = null;
    notifyListeners();
  }

  Future<void> verifyProfilePhoto(Uint8List photo) async {
    final selfie = _selfie?.reference;
    if (_state.screen != AppScreen.photos || _verification != null) return;
    if (selfie == null) {
      go(AppScreen.selfie);
      return;
    }
    final token = CancelToken();
    _verification = token;
    try {
      final matches = await _faceVerifier.verify(
        selfie: selfie,
        profilePhoto: photo,
        cancelToken: token,
      );
      if (!identical(_verification, token)) return;
      if (!matches) {
        throw const FaceVerificationException(
          'The photo does not match your selfie. Try another photo or retake your selfie.',
        );
      }
      _matchedPhoto = photo;
      _uploadedAvatar = null;
      _verification = null;
      go(AppScreen.vibe);
    } on DioException catch (error) {
      if (!CancelToken.isCancel(error)) rethrow;
    } finally {
      if (identical(_verification, token)) _verification = null;
    }
  }

  Future<OtpRequestStatus> requestOtp() async {
    if (isLive) {
      if (authBusy) return OtpRequestStatus.sent;
      authBusy = true;
      notifyListeners();
      final phone = '+91${_state.phone}';
      final screen = _state.screen;
      try {
        final signedIn = await session!.sendCode(phone);
        if (_state.screen != screen || '+91${_state.phone}' != phone) {
          return OtpRequestStatus.sent;
        }
        if (signedIn) {
          final authenticated = await _exchangePhoneSession(
            phone,
            fromLogin: true,
          );
          if (_state.screen == screen && '+91${_state.phone}' == phone) {
            _applyProfile(
              authenticated.profile,
              uid: authenticated.uid,
              phone: phone,
            );
          }
        } else {
          _set(_state.copyWith(screen: AppScreen.otp, otp: ''));
        }
        return OtpRequestStatus.sent;
      } finally {
        authBusy = false;
        notifyListeners();
      }
    }
    final now = DateTime.now();
    final blockedUntil = DateTime.tryParse(_state.otpBlockedUntil);
    if (blockedUntil != null && blockedUntil.isAfter(now)) {
      return OtpRequestStatus.blocked;
    }

    final windowStart = DateTime.tryParse(_state.otpWindowStartedAt);
    final inWindow =
        windowStart != null && now.difference(windowStart).inMinutes < 10;
    final attempts = inWindow ? _state.otpRequestCount : 0;
    if (attempts >= 3) {
      _set(
        _state.copyWith(
          otpBlockedUntil: now.add(const Duration(hours: 1)).toIso8601String(),
        ),
      );
      return OtpRequestStatus.blocked;
    }

    final returningUser =
        _state.onboardingComplete && _state.phone == _state.registeredPhone;
    _selfie = null;
    _matchedPhoto = null;
    final authState = returningUser
        ? _state
        : _state.copyWith(
            firstName: '',
            lastName: '',
            birthDay: '',
            birthMonth: '',
            birthYear: '',
            gender: '',
            bio: '',
          );
    _set(
      authState.copyWith(
        screen: AppScreen.otp,
        otp: '',
        otpRequestCount: attempts + 1,
        otpWindowStartedAt: inWindow
            ? _state.otpWindowStartedAt
            : now.toIso8601String(),
        otpBlockedUntil: '',
      ),
    );
    return OtpRequestStatus.sent;
  }

  Future<void> verifyOtp(
    Future<void> Function() showSuccess, {
    VoidCallback? onFirebaseVerified,
  }) async {
    if (_state.screen != AppScreen.otp || authBusy) return;
    final phone = '+91${_state.phone}';
    if (isLive) {
      authBusy = true;
      notifyListeners();
      bool stillEnteringCode() =>
          _state.screen == AppScreen.otp && '+91${_state.phone}' == phone;
      try {
        await session!.verify(phone, _state.otp);
        if (!stillEnteringCode()) return;
        onFirebaseVerified?.call();
        final authenticated = await _exchangePhoneSession(
          phone,
          fromLogin: true,
        );
        if (!stillEnteringCode()) return;
        await showSuccess();
        if (stillEnteringCode()) {
          _applyProfile(
            authenticated.profile,
            uid: authenticated.uid,
            phone: phone,
          );
        }
      } finally {
        authBusy = false;
        notifyListeners();
      }
    } else {
      await showSuccess();
      if (_state.screen != AppScreen.otp) return;
      go(
        _state.onboardingComplete && _state.phone == _state.registeredPhone
            ? AppScreen.explore
            : AppScreen.about,
      );
    }
  }

  Future<void> prepareNearby({required bool allow}) async {
    _nearbyOptIn = false;
    if (!isLive || !allow) return;
    try {
      await _ensureLocationPermission(prompt: true);
      _nearbyOptIn = true;
    } on Exception {
      // Location can be enabled from Explore after the profile is saved.
    }
  }

  Duration get otpBlockRemaining {
    final until = DateTime.tryParse(_state.otpBlockedUntil);
    if (until == null) return Duration.zero;
    final remaining = until.difference(DateTime.now());
    return remaining.isNegative ? Duration.zero : remaining;
  }

  Future<void> completeOnboarding() async {
    if (_finishingOnboarding || _state.screen != AppScreen.location) return;
    final photo = _matchedPhoto;
    if (photo == null) {
      go(AppScreen.photos);
      return;
    }
    final phone = _state.phone;
    final previousPhotoId = _state.profilePhotoId;
    _finishingOnboarding = true;
    try {
      if (isLive) {
        await saveDetails(forSignup: true);
        final uploaded = _uploadedAvatar ??= await api!.uploadMedia(
          await FaceVerificationService.prepareAvatarUpload(photo),
          purpose: 'avatar',
        );
        final response = await api!.request(
          'PUT',
          '/v1/me/avatar',
          body: {'publicId': uploaded.publicId},
        );
        avatarUrl = uploaded.url;
        if (response is Map<String, dynamic>) {
          final payload = response['data'];
          final data = payload is Map<String, dynamic> ? payload : response;
          final me = data['me'];
          final updated = me is Map<String, dynamic> ? me : data;
          avatarUrl =
              TetcheApi.photoUrl(updated['avatarUrl'] ?? updated['avatar']) ??
              avatarUrl;
        }
        _savedPhoto = photo;
        _selfie = null;
        _matchedPhoto = null;
        _uploadedAvatar = null;
        _savedSignupDetails = null;
        _set(
          _state.copyWith(
            onboardingComplete: true,
            registeredPhone: phone,
            screen: AppScreen.explore,
          ),
        );
        await _persistProfile();
        resumeNotifications();
        return;
      }
      final photoId = await _photoStore.save(photo);
      if (_state.screen != AppScreen.location ||
          _state.phone != phone ||
          !identical(_matchedPhoto, photo)) {
        await _removeSavedPhoto(photoId);
        return;
      }
      _savedPhoto = photo;
      _selfie = null;
      _matchedPhoto = null;
      _set(
        _state.copyWith(
          onboardingComplete: true,
          registeredPhone: phone,
          profilePhotoId: photoId,
          screen: AppScreen.explore,
        ),
      );
      await _removeSavedPhoto(previousPhotoId);
    } finally {
      _finishingOnboarding = false;
    }
  }

  Future<void> _ensureLocationPermission({required bool prompt}) async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const TetcheApiException('Turn on location to see who’s nearby.');
    }
    var permission = await Geolocator.checkPermission();
    if (prompt && permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission != LocationPermission.whileInUse &&
        permission != LocationPermission.always) {
      throw const TetcheApiException(
        'Allow location while using Tetche to look nearby.',
      );
    }
  }

  bool get _exploreInForeground =>
      _state.screen == AppScreen.explore &&
      WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;

  Future<void> refreshNearby({bool prompt = false}) async {
    final client = api;
    if (client == null || nearbyBusy || !_exploreInForeground) {
      return;
    }
    if (!_nearbyOptIn && !prompt) return;
    nearbyBusy = true;
    nearbyError = null;
    notifyListeners();
    final userId = accountId;
    try {
      await _ensureLocationPermission(prompt: prompt);
      if (accountId != userId) return;
      _nearbyOptIn = true;
      if (!_exploreInForeground) return;
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 15),
        ),
      );
      if (accountId != userId || !_exploreInForeground) return;
      final coordinates = {
        'lat': position.latitude,
        'lng': position.longitude,
        'accuracy': position.accuracy,
      };
      final last = _lastLocationPing;
      if (_state.visible &&
          (last == null ||
              DateTime.now().difference(last) >=
                  const Duration(seconds: 120))) {
        await client.request('POST', '/v1/location', body: coordinates);
        _lastLocationPing = DateTime.now();
      }
      if (accountId != userId || !_exploreInForeground) return;
      final result = await client.request(
        'POST',
        '/v1/explore',
        body: coordinates,
      );
      final rows = TetcheApi.entries(result, 'people');
      if (accountId == userId) {
        nearbyPeople = [
          for (final row in rows)
            if (TetcheApi.id(row) != userId) SocialRepository.person(row),
        ];
        nearbyLoaded = true;
      }
    } on Exception catch (error) {
      if (accountId == userId) {
        nearbyPeople = const [];
        nearbyError = error is TetcheApiException
            ? error.message
            : 'Could not get your location. Try again.';
      }
    } finally {
      nearbyBusy = false;
      notifyListeners();
    }
  }

  void chooseProfile(String id) =>
      _set(_state.copyWith(profileId: id, screen: AppScreen.profile));
  void openChat(String id) =>
      _set(_state.copyWith(profileId: id, screen: AppScreen.chat));
  void openConversation(Conversation conversation) {
    activeChat = conversation;
    _set(_state.copyWith(screen: AppScreen.chat));
  }

  void updateConversationPeer(Conversation conversation, Person peer) {
    final current = activeChat;
    if (!identical(current, conversation) || _state.screen != AppScreen.chat) {
      return;
    }
    final previous = conversation.person;
    if (previous?.id == peer.id &&
        previous?.name == peer.name &&
        previous?.avatarUrl == peer.avatarUrl) {
      return;
    }
    activeChat = conversation.withPerson(peer);
    notifyListeners();
  }

  Future<void> respondToRequest(
    SocialRequest request, {
    required bool accept,
    required bool incoming,
  }) async {
    final account = accountId;
    await social!.respond(request, accept: accept, incoming: incoming);
    if (incoming && accept && account == accountId) {
      notificationsRevision++;
      notifyListeners();
    }
  }

  void connect() => _set(
    _state.copyWith(
      acceptedRequestIds: {..._state.acceptedRequestIds, _state.profileId},
      screen: AppScreen.connected,
    ),
  );
  void setRequestTab(String value) => _set(_state.copyWith(requestTab: value));

  void requestChat(String id) =>
      _set(_state.copyWith(chatRequestIds: {..._state.chatRequestIds, id}));

  void requestMate(String id) =>
      _set(_state.copyWith(mateRequestIds: {..._state.mateRequestIds, id}));

  void toggleOrbit(String id) {
    final next = {..._state.orbitIds};
    if (!next.remove(id)) next.add(id);
    _set(_state.copyWith(orbitIds: next));
  }

  void addPhotoPost() => _set(_state.copyWith(postCount: _state.postCount + 1));

  void markNotificationsRead() =>
      _set(_state.copyWith(hasUnreadNotifications: false));

  void dismissRequest(String id) {
    _set(
      _state.copyWith(dismissedRequestIds: {..._state.dismissedRequestIds, id}),
    );
  }

  void acceptRequest(String id) {
    _set(
      _state.copyWith(
        acceptedRequestIds: {..._state.acceptedRequestIds, id},
        chatAccessIds: {..._state.chatAccessIds, id},
        mateAccessIds: {..._state.mateAccessIds, id},
        dismissedRequestIds: {..._state.dismissedRequestIds, id},
        profileId: id,
        screen: AppScreen.connected,
      ),
    );
  }

  void acceptChatRequest(String id) {
    _set(
      _state.copyWith(
        chatAccessIds: {..._state.chatAccessIds, id},
        dismissedRequestIds: {..._state.dismissedRequestIds, id},
        profileId: id,
        screen: AppScreen.chat,
      ),
    );
  }

  void acceptMateRequest(String id) => acceptRequest(id);

  Future<void> toggleVisible() async {
    if (_visibilityBusy) return;
    final visible = !_state.visible;
    if (isLive) {
      _visibilityBusy = true;
      try {
        if (visible) {
          await _ensureLocationPermission(prompt: true);
          _nearbyOptIn = true;
        }
        await api!.request(
          'PUT',
          '/v1/me/visibility',
          body: {'visible': visible, if (visible) 'locationConsent': true},
        );
        _lastLocationPing = null;
      } finally {
        _visibilityBusy = false;
      }
    }
    _set(_state.copyWith(visible: visible));
    if (isLive) await _persistProfile();
    if (visible) unawaited(refreshNearby());
  }

  void toggleShowAge() => _set(_state.copyWith(showAge: !_state.showAge));
  void toggleShowActive() =>
      _set(_state.copyWith(showActive: !_state.showActive));
  void toggleHideContacts() =>
      _set(_state.copyWith(hideContacts: !_state.hideContacts));
  void toggleScreenshotAlerts() =>
      _set(_state.copyWith(screenshotAlerts: !_state.screenshotAlerts));

  void sendMessage(String message) {
    final trimmed = message.trim();
    if (trimmed.isEmpty) return;
    _set(
      _state.copyWith(
        chatMessages: {
          ..._state.chatMessages,
          _state.profileId: [..._state.messages, trimmed],
        },
      ),
    );
  }

  void sendQuickReply(String message) {
    sendMessage(message);
    go(AppScreen.chat);
  }

  Future<void> deleteAccount() async {
    if (isLive) await api!.request('DELETE', '/v1/me');
    await reset();
  }

  Future<void> reset() async {
    final previousUid = _firebaseUid;
    final previousAccountId = accountId;
    if (isLive) {
      await _notifications?.stop();
      await session!.signOut();
      api!.clearCache();
      _firebaseUid = null;
      await _profileCacheWrite;
      await _cache.clearLiveProfile();
      if (previousUid != null) await _cache.clearChatHistory(previousUid);
      if (previousAccountId != null && previousAccountId != previousUid) {
        await _cache.clearChatHistory(previousAccountId);
      }
      accountId = null;
      avatarUrl = null;
      _savedDob = null;
      _savedSignupDetails = null;
      _uploadedAvatar = null;
      _savedPhoto = null;
      _selfie = null;
      _matchedPhoto = null;
      activeChat = null;
      social?.clearChatPeers();
      _nearbyOptIn = false;
      nearbyPeople = const [];
      nearbyLoaded = false;
      nearbyError = null;
      _lastLocationPing = null;
      _set(const AppState(screen: AppScreen.welcome));
      return;
    }
    final photoId = _state.profilePhotoId;
    _selfie = null;
    _matchedPhoto = null;
    _savedPhoto = null;
    await _cache.clear();
    _set(const AppState());
    await _removeSavedPhoto(photoId);
  }

  Future<void> _removeSavedPhoto(String id) async {
    try {
      await _photoStore.remove(id);
    } on Exception {
      // The app no longer references the old photo.
    }
  }
}
