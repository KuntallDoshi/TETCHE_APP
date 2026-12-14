import 'package:tetche/models/person.dart';

enum AppScreen {
  splash,
  welcome,
  phone,
  otp,
  about,
  selfie,
  photos,
  vibe,
  location,
  explore,
  profile,
  connected,
  requests,
  chats,
  chat,
  me,
  editProfile,
  visibility,
}

class AppState {
  const AppState({
    this.screen = AppScreen.splash,
    this.phone = '',
    this.otp = '',
    this.firstName = '',
    this.lastName = '',
    this.birthDay = '',
    this.birthMonth = '',
    this.birthYear = '',
    this.gender = '',
    this.bio = '',
    this.recoveryEmail = '',
    this.registeredPhone = '',
    this.visible = true,
    this.showAge = true,
    this.showActive = false,
    this.hideContacts = true,
    this.screenshotAlerts = true,
    this.requestTab = 'received',
    this.profileId = 'rk',
    this.chatMessages = const {},
    this.profilePhotoId = '',
    this.postCount = 6,
    this.hasUnreadNotifications = true,
    this.onboardingComplete = false,
    this.otpRequestCount = 0,
    this.otpWindowStartedAt = '',
    this.otpBlockedUntil = '',
    this.dismissedRequestIds = const {},
    this.acceptedRequestIds = const {},
    this.chatRequestIds = const {},
    this.mateRequestIds = const {},
    this.chatAccessIds = const {},
    this.mateAccessIds = const {},
    this.orbitIds = const {},
  });

  final AppScreen screen;
  final String phone, otp, firstName, lastName;
  final String birthDay, birthMonth, birthYear, gender, bio, recoveryEmail;
  final String registeredPhone;
  final bool visible, showAge, showActive, hideContacts, screenshotAlerts;
  final String requestTab, profileId;
  final Map<String, List<String>> chatMessages;
  List<String> get messages => chatMessages[profileId] ?? const [];
  final String profilePhotoId;
  final int postCount;
  final bool hasUnreadNotifications;
  final bool onboardingComplete;
  final int otpRequestCount;
  final String otpWindowStartedAt, otpBlockedUntil;
  final Set<String> dismissedRequestIds, acceptedRequestIds;
  final Set<String> chatRequestIds, mateRequestIds;
  final Set<String> chatAccessIds, mateAccessIds, orbitIds;

  String get initials => firstInitial(firstName);

  AppState copyWith({
    AppScreen? screen,
    String? phone,
    String? otp,
    String? firstName,
    String? lastName,
    String? birthDay,
    String? birthMonth,
    String? birthYear,
    String? gender,
    String? bio,
    String? recoveryEmail,
    String? registeredPhone,
    bool? visible,
    bool? showAge,
    bool? showActive,
    bool? hideContacts,
    bool? screenshotAlerts,
    String? requestTab,
    String? profileId,
    Map<String, List<String>>? chatMessages,
    String? profilePhotoId,
    int? postCount,
    bool? hasUnreadNotifications,
    bool? onboardingComplete,
    int? otpRequestCount,
    String? otpWindowStartedAt,
    String? otpBlockedUntil,
    Set<String>? dismissedRequestIds,
    Set<String>? acceptedRequestIds,
    Set<String>? chatRequestIds,
    Set<String>? mateRequestIds,
    Set<String>? chatAccessIds,
    Set<String>? mateAccessIds,
    Set<String>? orbitIds,
  }) => AppState(
    screen: screen ?? this.screen,
    phone: phone ?? this.phone,
    otp: otp ?? this.otp,
    firstName: firstName ?? this.firstName,
    lastName: lastName ?? this.lastName,
    birthDay: birthDay ?? this.birthDay,
    birthMonth: birthMonth ?? this.birthMonth,
    birthYear: birthYear ?? this.birthYear,
    gender: gender ?? this.gender,
    bio: bio ?? this.bio,
    recoveryEmail: recoveryEmail ?? this.recoveryEmail,
    registeredPhone: registeredPhone ?? this.registeredPhone,
    visible: visible ?? this.visible,
    showAge: showAge ?? this.showAge,
    showActive: showActive ?? this.showActive,
    hideContacts: hideContacts ?? this.hideContacts,
    screenshotAlerts: screenshotAlerts ?? this.screenshotAlerts,
    requestTab: requestTab ?? this.requestTab,
    profileId: profileId ?? this.profileId,
    chatMessages: chatMessages ?? this.chatMessages,
    profilePhotoId: profilePhotoId ?? this.profilePhotoId,
    postCount: postCount ?? this.postCount,
    hasUnreadNotifications:
        hasUnreadNotifications ?? this.hasUnreadNotifications,
    onboardingComplete: onboardingComplete ?? this.onboardingComplete,
    otpRequestCount: otpRequestCount ?? this.otpRequestCount,
    otpWindowStartedAt: otpWindowStartedAt ?? this.otpWindowStartedAt,
    otpBlockedUntil: otpBlockedUntil ?? this.otpBlockedUntil,
    dismissedRequestIds: dismissedRequestIds ?? this.dismissedRequestIds,
    acceptedRequestIds: acceptedRequestIds ?? this.acceptedRequestIds,
    chatRequestIds: chatRequestIds ?? this.chatRequestIds,
    mateRequestIds: mateRequestIds ?? this.mateRequestIds,
    chatAccessIds: chatAccessIds ?? this.chatAccessIds,
    mateAccessIds: mateAccessIds ?? this.mateAccessIds,
    orbitIds: orbitIds ?? this.orbitIds,
  );

  Map<String, Object> toCache() => {
    'screen': screen.name,
    'phone': phone,
    'otp': otp,
    'firstName': firstName,
    'lastName': lastName,
    'birthDay': birthDay,
    'birthMonth': birthMonth,
    'birthYear': birthYear,
    'gender': gender,
    'bio': bio,
    'recoveryEmail': recoveryEmail,
    'registeredPhone': registeredPhone,
    'visible': visible,
    'showAge': showAge,
    'showActive': showActive,
    'hideContacts': hideContacts,
    'screenshotAlerts': screenshotAlerts,
    'requestTab': requestTab,
    'profileId': profileId,
    'chatMessages': chatMessages,
    'profilePhotoId': profilePhotoId,
    'postCount': postCount,
    'hasUnreadNotifications': hasUnreadNotifications,
    'onboardingComplete': onboardingComplete,
    'otpRequestCount': otpRequestCount,
    'otpWindowStartedAt': otpWindowStartedAt,
    'otpBlockedUntil': otpBlockedUntil,
    'dismissedRequestIds': dismissedRequestIds.toList(),
    'acceptedRequestIds': acceptedRequestIds.toList(),
    'chatRequestIds': chatRequestIds.toList(),
    'mateRequestIds': mateRequestIds.toList(),
    'chatAccessIds': chatAccessIds.toList(),
    'mateAccessIds': mateAccessIds.toList(),
    'orbitIds': orbitIds.toList(),
  };

  factory AppState.fromCache(Map<String, dynamic> map) {
    final screenName = map['screen'] as String?;
    final cachedScreen = AppScreen.values
        .where((value) => value.name == screenName)
        .firstOrNull;
    return AppState(
      screen: cachedScreen ?? AppScreen.splash,
      phone: map['phone'] as String? ?? '',
      otp: map['otp'] as String? ?? '',
      firstName: map['firstName'] as String? ?? '',
      lastName: map['lastName'] as String? ?? '',
      birthDay: map['birthDay'] as String? ?? '',
      birthMonth: map['birthMonth'] as String? ?? '',
      birthYear: map['birthYear'] as String? ?? '',
      gender: map['gender'] as String? ?? '',
      bio: map['bio'] as String? ?? '',
      recoveryEmail: map['recoveryEmail'] as String? ?? '',
      registeredPhone: map['registeredPhone'] as String? ?? '',
      visible: map['visible'] as bool? ?? true,
      showAge: map['showAge'] as bool? ?? true,
      showActive: map['showActive'] as bool? ?? false,
      hideContacts: map['hideContacts'] as bool? ?? true,
      screenshotAlerts: map['screenshotAlerts'] as bool? ?? true,
      requestTab: map['requestTab'] as String? ?? 'received',
      profileId: map['profileId'] as String? ?? 'rk',
      chatMessages: {
        if (map['messages'] case final List<dynamic> legacy)
          'rk': legacy.whereType<String>().toList(),
        if (map['chatMessages'] case final Map<String, dynamic> conversations)
          for (final entry in conversations.entries)
            if (entry.value case final List<dynamic> messages)
              entry.key: messages.whereType<String>().toList(),
      },
      profilePhotoId: map['profilePhotoId'] as String? ?? '',
      postCount: map['postCount'] as int? ?? 6,
      hasUnreadNotifications: map['hasUnreadNotifications'] as bool? ?? true,
      onboardingComplete: map['onboardingComplete'] as bool? ?? false,
      otpRequestCount: map['otpRequestCount'] as int? ?? 0,
      otpWindowStartedAt: map['otpWindowStartedAt'] as String? ?? '',
      otpBlockedUntil: map['otpBlockedUntil'] as String? ?? '',
      dismissedRequestIds: Set<String>.from(
        map['dismissedRequestIds'] as List? ?? const [],
      ),
      acceptedRequestIds: Set<String>.from(
        map['acceptedRequestIds'] as List? ?? const [],
      ),
      chatRequestIds: Set<String>.from(
        map['chatRequestIds'] as List? ?? const [],
      ),
      mateRequestIds: Set<String>.from(
        map['mateRequestIds'] as List? ?? const [],
      ),
      chatAccessIds: Set<String>.from(
        map['chatAccessIds'] as List? ?? const [],
      ),
      mateAccessIds: Set<String>.from(
        map['mateAccessIds'] as List? ??
            map['acceptedRequestIds'] as List? ??
            const [],
      ),
      orbitIds: Set<String>.from(map['orbitIds'] as List? ?? const []),
    );
  }
}
