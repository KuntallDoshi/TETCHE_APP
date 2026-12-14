# Tetche Flutter app

Flutter app for iOS and Android, based on the shared Tetche design.

## Architecture

The code follows MVC with a lightweight provider layer:

- `lib/models/` — immutable app state and nearby-person data.
- `lib/controllers/` — navigation, profile, privacy, and session state.
- `lib/views/` — the router, screen groups, and reusable widgets.
- `lib/providers/` — an `InheritedNotifier` bridge between controller and views.
- `lib/services/` — Firebase phone sign-in and push notifications, the Dio staging client, and the local demo cache.
- `lib/core/` — brand palette and global theme.

## Screen coverage

Splash, phone and OTP, profile setup, guided selfie, Explore, private profiles,
requests, chats, photos, and visibility.

## Staging setup

Use the Firebase project configured to issue ID tokens for the Tetche staging API.
Register Android and iOS apps with the package and bundle ID
`com.tetche.tetche`, then enable Phone as a sign-in provider and create a Firebase
test phone number. Keep service-account credentials in the backend.

- Android accepts the Firebase client file at
  `android/app/google-services.json`. Register the debug and release signing
  fingerprints in Firebase for app verification.
- For iOS, use the Dart defines below or add `GoogleService-Info.plist` to the
  Runner target's resources. Set `TETCHE_FIREBASE_IOS_URL_SCHEME` to the app's
  Encoded App ID from Firebase in your Xcode build settings for reCAPTCHA.
  Enable push for the app identifier and upload its APNs signing key to Firebase.

Alternatively, pass a local JSON file through
`--dart-define-from-file=/path/to/tetche-staging.json`. The supported keys are
`TETCHE_FIREBASE_PROJECT_ID`, `TETCHE_FIREBASE_SENDER_ID`,
`TETCHE_FIREBASE_ANDROID_API_KEY`, `TETCHE_FIREBASE_ANDROID_APP_ID`,
`TETCHE_FIREBASE_IOS_API_KEY`, `TETCHE_FIREBASE_IOS_APP_ID`, and optionally
`TETCHE_FIREBASE_IOS_BUNDLE_ID`. These are Firebase mobile client identifiers.

The app exchanges the Firebase ID token at `/v1/auth/session` and reads
`GET /v1/me` when resuming a session. A confirmed profile is cached per Firebase
account for use when staging is unreachable. Firebase manages sign-in
restoration. Cached API reads live in memory for up to 30 seconds and are
invalidated on writes and sign-out.
Explore uses foreground location. Signed-in users can enable push from My profile.

`flutter run` uses staging. Use `flutter run --dart-define=TETCHE_DEMO=true`
for the local demo in a debug build.

```sh
flutter pub get
flutter run
```

## Face verification

The guided selfie uses Flutter Camera and on-device ML Kit Face Detection.
It captures five poses for an on-device review. The current verifier
receives the straight-on frame and the profile photo as two separate images.
ML Kit checks the pose. The backend decides the identity match. Verifying
the full pose sequence requires a multi-frame backend contract.

The app uses the shared `TetcheApi.baseUrl` and sends a Firebase bearer token
with `POST /v1/face/verify`. The request is multipart with `image1` (selfie)
and `image2` (profile photo). A successful response contains the boolean
`is_same_person`.

Mount `createFaceVerificationHandler` from `tool/face_verification_handler.mjs`
on that route in the Tetche backend. Use its existing Firebase ID token verifier
and rate limiting. Set `providerApiKey` from the backend secret store. The
handler expects the original Node request stream, so mount it before any
middleware that parses multipart bodies. It sends the two photos over HTTPS
to `https://labs.tirthcodes.dev/face-verification/verify`. The provider's
`/health` route reports availability.

For another approved HTTPS deployment, set `TETCHE_FACE_VERIFICATION_URL` at
build time. The app sends its Firebase bearer token only to the origin in
`TetcheApi.baseUrl`.

To test the original provider directly while the staging route is being
deployed, put a JSON object with `TETCHE_DEBUG_FACE_API_KEY` in the ignored
`.tetche-face.local.json` file and launch from the project root:

```sh
flutter run --dart-define-from-file=.tetche-face.local.json
```

With that config, **Match photos** uses the provider’s authenticated HTTPS
route. You can also tap **Test with provider key** to enter a key for one
attempt. Use the local JSON file only for debug builds. Release builds use the
Tetche backend route.

## Verify

```sh
flutter analyze
```

The app bundles the Outfit font and the supplied Original Cobalt Tetche logo and
launcher icon locally, so brand rendering does not depend on a network request.
