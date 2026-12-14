import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:tetche/core/app_theme.dart';
import 'package:tetche/models/app_state.dart';
import 'package:tetche/models/guided_selfie.dart';
import 'package:tetche/providers/app_provider.dart';
import 'package:tetche/services/face_verification_service.dart';
import 'package:tetche/services/tetche_api.dart';
import 'package:tetche/views/screens/guided_selfie_capture.dart';
import 'package:tetche/views/widgets/face_match_scan.dart';
import 'package:tetche/views/widgets/tetche_widgets.dart';

class AboutScreen extends StatefulWidget {
  const AboutScreen({super.key, this.editing = false});

  final bool editing;

  @override
  State<AboutScreen> createState() => _AboutScreenState();
}

class _AboutScreenState extends State<AboutScreen> {
  bool _saving = false;
  bool get editing => widget.editing;

  @override
  Widget build(BuildContext context) {
    final controller = AppProvider.watch(context);
    final state = controller.state;
    return TetchePage(
      child: CustomScrollView(
        slivers: [
          SliverFillRemaining(
            hasScrollBody: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FormTopBar(
                  backTo: editing ? AppScreen.me : AppScreen.otp,
                  step: editing ? null : '1/5',
                ),
                PageTitle(
                  editing ? 'edit profile' : "who's this?",
                  compact: true,
                ),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.ink,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Row(
                    children: [
                      const PersonAvatar(tone: 2, size: 42),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'People nearby will see you as',
                              style: TextStyle(
                                color: AppColors.white,
                                fontSize: 11,
                              ),
                            ),
                            Text(
                              state.initials,
                              style: const TextStyle(
                                color: AppColors.white,
                                fontWeight: FontWeight.w800,
                                fontSize: 18,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: _nameField(
                        'First name',
                        state.firstName,
                        (value) => controller.setName(first: value),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _nameField(
                        'Last name · optional',
                        state.lastName,
                        (value) => controller.setName(last: value),
                      ),
                    ),
                  ],
                ),
                const FieldLabel('Birthday'),
                OutlinedButton.icon(
                  icon: const Icon(Icons.calendar_today_outlined),
                  label: Text(
                    controller.birthday == null
                        ? 'Choose your date of birth'
                        : MaterialLocalizations.of(
                            context,
                          ).formatMediumDate(controller.birthday!),
                  ),
                  onPressed: controller.birthdayLocked
                      ? null
                      : () async {
                          FocusScope.of(context).unfocus();
                          final now = DateTime.now();
                          final last = DateTime(
                            now.year - 18,
                            now.month,
                            now.day
                                .clamp(
                                  1,
                                  DateTime(now.year - 18, now.month + 1, 0).day,
                                )
                                .toInt(),
                          );
                          final saved = controller.birthday;
                          final picked = await showDatePicker(
                            context: context,
                            firstDate: DateTime(1901),
                            lastDate: last,
                            initialDate: saved != null && !saved.isAfter(last)
                                ? saved
                                : last,
                            initialDatePickerMode: DatePickerMode.year,
                            helpText: 'Choose your birthday',
                          );
                          if (picked != null && mounted) {
                            controller.setBirthday(
                              day: picked.day.toString().padLeft(2, '0'),
                              month: picked.month.toString().padLeft(2, '0'),
                              year: picked.year.toString(),
                            );
                          }
                        },
                ),
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text(
                    'Only your age is shown. tetche is 18+.',
                    style: TextStyle(fontSize: 11, color: AppColors.muted),
                  ),
                ),
                const FieldLabel('Gender'),
                Wrap(
                  spacing: 7,
                  runSpacing: 7,
                  children: ['Woman', 'Man', 'Non-binary', 'Other']
                      .map(
                        (value) => TetcheChip(
                          label: value,
                          selected: state.gender == value,
                          onTap: () => controller.setGender(value),
                        ),
                      )
                      .toList(),
                ),
                const Spacer(),
                PrimaryButton(
                  label: _saving
                      ? 'Saving…'
                      : editing
                      ? 'Done'
                      : 'Next',
                  enabled:
                      state.firstName.trim().isNotEmpty &&
                      controller.isAdult &&
                      state.gender.isNotEmpty &&
                      !_saving,
                  onPressed: () async {
                    if (!editing) return controller.go(AppScreen.selfie);
                    setState(() => _saving = true);
                    try {
                      await controller.saveDetails();
                      if (mounted) controller.go(AppScreen.me);
                    } on TetcheApiException catch (error) {
                      if (mounted)
                        showPrototypeMessage(this.context, error.message);
                    } finally {
                      if (mounted) setState(() => _saving = false);
                    }
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _nameField(
    String label,
    String value,
    ValueChanged<String> onChanged,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      FieldLabel(label),
      TextFormField(initialValue: value, onChanged: onChanged),
    ],
  );
}

class SelfieScreen extends StatefulWidget {
  const SelfieScreen({super.key});

  @override
  State<SelfieScreen> createState() => _SelfieScreenState();
}

class _VerificationPage extends StatelessWidget {
  const _VerificationPage({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => TetchePage(
    child: LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight),
          child: IntrinsicHeight(child: child),
        ),
      ),
    ),
  );
}

Future<Uint8List?> _pickProfilePhoto() async {
  try {
    final file = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      requestFullMetadata: false,
    );
    return file == null
        ? null
        : await FaceVerificationService.preparePhoto(file);
  } on PlatformException catch (error) {
    throw FaceVerificationException(switch (error.code) {
      'photo_access_denied' || 'photo_access_restricted' =>
        'Allow photo access in Settings to choose a picture.',
      _ => 'Could not open your photos. Please try again.',
    });
  } on UnsupportedError {
    throw const FaceVerificationException(
      'Photo selection is unavailable on this device.',
    );
  }
}

class _SelfieScreenState extends State<SelfieScreen> {
  bool _capturing = false;

  Future<void> _takeSelfie() async {
    if (_capturing) return;
    final controller = AppProvider.read(context);
    setState(() => _capturing = true);
    try {
      final capture = await Navigator.of(context).push<GuidedSelfie>(
        MaterialPageRoute(builder: (_) => const GuidedSelfieCapture()),
      );
      if (mounted && capture != null) controller.setSelfie(capture);
    } finally {
      if (mounted) setState(() => _capturing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = AppProvider.watch(context);
    final capture = controller.selfie;
    return _VerificationPage(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const FormTopBar(backTo: AppScreen.about, step: '2/5'),
          PageTitle(
            capture == null ? 'Take a quick selfie' : 'Review your selfie',
            copy: capture == null
                ? 'Follow the five prompts on camera. Tetche will capture each pose as you hold still.'
                : 'We’ll use the straight-on photo to check your profile picture.',
            compact: true,
          ),
          const SizedBox(height: 20),
          const Spacer(),
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 300),
              child: _SelfiePreview(capture: capture),
            ),
          ),
          const SizedBox(height: 16),
          if (capture == null)
            const Text(
              'Face a light and hold your phone at eye level.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.muted, height: 1.4),
            )
          else
            Center(
              child: TextButton.icon(
                onPressed: _capturing ? null : _takeSelfie,
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Retake selfie'),
              ),
            ),
          const Spacer(),
          PrimaryButton(
            label: capture == null ? 'Open camera' : 'Continue',
            enabled: !_capturing,
            onPressed: capture == null
                ? _takeSelfie
                : () => controller.go(AppScreen.photos),
          ),
        ],
      ),
    );
  }
}

class _SelfiePreview extends StatelessWidget {
  const _SelfiePreview({required this.capture});

  final GuidedSelfie? capture;

  @override
  Widget build(BuildContext context) {
    final selfie = capture;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.softCobalt,
        borderRadius: BorderRadius.circular(26),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 132,
              height: 166,
              child: DecoratedBox(
                position: DecorationPosition.foreground,
                decoration: BoxDecoration(
                  border: Border.all(color: AppColors.cobalt, width: 2),
                  borderRadius: BorderRadius.circular(100),
                ),
                child: ClipOval(
                  child: selfie == null
                      ? const ColoredBox(
                          color: AppColors.white,
                          child: Icon(
                            Icons.face_retouching_natural_outlined,
                            color: AppColors.cobalt,
                            size: 58,
                          ),
                        )
                      : Image.memory(
                          selfie.reference,
                          fit: BoxFit.cover,
                          cacheWidth: 448,
                          semanticLabel: 'Straight-on selfie',
                        ),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Wrap(
              spacing: 7,
              runSpacing: 7,
              alignment: WrapAlignment.center,
              children: [
                for (final pose in SelfiePose.values)
                  SizedBox(
                    width: 34,
                    height: 38,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: selfie == null
                          ? Tooltip(
                              message: pose.prompt,
                              child: ColoredBox(
                                color: AppColors.white,
                                child: Icon(
                                  pose.icon,
                                  size: 17,
                                  color: AppColors.cobalt,
                                ),
                              ),
                            )
                          : Image.memory(
                              selfie.poses[pose]!,
                              fit: BoxFit.cover,
                              cacheWidth: 108,
                              semanticLabel: pose.prompt,
                            ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class PhotosScreen extends StatefulWidget {
  const PhotosScreen({super.key});

  @override
  State<PhotosScreen> createState() => _PhotosScreenState();
}

class _PhotosScreenState extends State<PhotosScreen> {
  Uint8List? _selectedPhoto;
  bool _picking = false;
  bool _matching = false;
  String? _error;

  Future<void> _selectPhoto() async {
    if (_picking || _matching) return;
    setState(() {
      _picking = true;
      _error = null;
    });
    try {
      final photo = await _pickProfilePhoto();
      if (mounted && photo != null) setState(() => _selectedPhoto = photo);
    } on FaceVerificationException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _matchPhoto(Uint8List photo) async {
    if (_picking || _matching) return;
    final controller = AppProvider.read(context);
    setState(() {
      _matching = true;
      _error = null;
    });
    try {
      await controller.verifyProfilePhoto(photo);
    } on FaceVerificationException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _matching = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = AppProvider.watch(context);
    final photo = _selectedPhoto ?? controller.matchedPhoto;
    final matched = photo != null && identical(photo, controller.matchedPhoto);
    final busy = _picking || _matching;
    return _VerificationPage(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const FormTopBar(backTo: AppScreen.selfie, step: '3/5'),
          const PageTitle(
            'Add your profile photo',
            copy:
                'Choose one clear photo of your face. We’ll match it with the selfie you just took.',
            compact: true,
          ),
          const Spacer(),
          Center(
            child: InkWell(
              onTap: busy ? null : _selectPhoto,
              borderRadius: BorderRadius.circular(26),
              child: Container(
                width: 240,
                height: 280,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: AppColors.softCobalt,
                  borderRadius: BorderRadius.circular(26),
                  border: Border.all(color: AppColors.line),
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    if (photo == null)
                      const Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.add_a_photo_outlined,
                            color: AppColors.cobalt,
                            size: 46,
                          ),
                          SizedBox(height: 10),
                          Text(
                            'Upload profile photo',
                            style: TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ],
                      )
                    else
                      Positioned.fill(
                        child: Image.memory(
                          photo,
                          fit: BoxFit.cover,
                          semanticLabel: 'Selected profile photo',
                        ),
                      ),
                    if (_matching) const FaceMatchScan(),
                    if (photo != null && !_matching)
                      Positioned(
                        right: 10,
                        bottom: 10,
                        child: Container(
                          width: 46,
                          height: 46,
                          decoration: BoxDecoration(
                            color: matched
                                ? const Color(0xFF20845D)
                                : AppColors.cobalt,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            matched
                                ? Icons.check_rounded
                                : Icons.photo_camera_outlined,
                            color: AppColors.white,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                matched ? Icons.verified_rounded : Icons.verified_user_outlined,
                size: 17,
                color: matched ? const Color(0xFF20845D) : AppColors.cobalt,
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  _error ??
                      (matched
                          ? 'Face matched. This photo is ready.'
                          : 'Your profile photo must match your selfie.'),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    color: _error != null
                        ? Theme.of(context).colorScheme.error
                        : matched
                        ? const Color(0xFF20845D)
                        : AppColors.muted,
                  ),
                ),
              ),
            ],
          ),
          const Spacer(),
          PrimaryButton(
            label: _matching
                ? 'Matching…'
                : matched
                ? 'Continue'
                : 'Match photos',
            enabled: photo != null && !busy,
            onPressed: () {
              if (matched) {
                controller.go(AppScreen.vibe);
              } else if (photo != null) {
                _matchPhoto(photo);
              }
            },
          ),
        ],
      ),
    );
  }
}

class FeaturesScreen extends StatelessWidget {
  const FeaturesScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final controller = AppProvider.watch(context);
    final state = controller.state;
    return TetchePage(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const FormTopBar(backTo: AppScreen.photos, step: '4/5'),
          const PageTitle(
            'how tetche works.',
            copy: 'Three simple privacy rules before you meet people nearby.',
            compact: true,
          ),
          _FeatureRow(
            number: '1',
            text: controller.isLive
                ? 'When you’re visible, nearby people see your initial and photo.'
                : 'Nearby starts private: people see an initial and rough distance, never your exact location.',
          ),
          const _FeatureRow(
            number: '2',
            text: 'Accept a chat request to start a private conversation.',
          ),
          _FeatureRow(
            number: '3',
            text: controller.isLive
                ? 'Accept a mate request to share your private photos with each other.'
                : 'Accepting a mate request unlocks the private feed; Orbit and Delulu are for closer, instant sharing.',
          ),
          FieldLabel(
            'Short bio · optional',
            trailing: '${state.bio.length}/80',
          ),
          TextFormField(
            initialValue: state.bio,
            maxLength: 80,
            maxLines: 2,
            minLines: 2,
            onChanged: controller.setBio,
            decoration: const InputDecoration(
              hintText: 'Altering eras is my alter ego.',
              counterText: '',
            ),
          ),
          const Spacer(),
          PrimaryButton(
            label: 'Next',
            onPressed: () => controller.go(AppScreen.location),
          ),
        ],
      ),
    );
  }
}

class _FeatureRow extends StatelessWidget {
  const _FeatureRow({required this.number, required this.text});

  final String number;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 30,
          height: 30,
          alignment: Alignment.center,
          decoration: const BoxDecoration(
            color: AppColors.cobalt,
            shape: BoxShape.circle,
          ),
          child: Text(
            number,
            style: const TextStyle(
              color: AppColors.white,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        const SizedBox(width: 11),
        Expanded(
          child: Text(text, style: const TextStyle(fontSize: 13, height: 1.35)),
        ),
      ],
    ),
  );
}

class LocationScreen extends StatefulWidget {
  const LocationScreen({super.key});

  @override
  State<LocationScreen> createState() => _LocationScreenState();
}

class _LocationScreenState extends State<LocationScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _sweep = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2300),
  )..repeat();
  bool _locating = false;

  @override
  void dispose() {
    _sweep.dispose();
    super.dispose();
  }

  Future<void> _allowLocation({bool allow = true}) async {
    if (_locating) return;
    final controller = AppProvider.read(context);
    setState(() => _locating = true);
    try {
      if (!controller.isLive) {
        await Future<void>.delayed(const Duration(milliseconds: 1450));
      } else {
        await controller.prepareNearby(allow: allow);
      }
      if (!mounted) return;
      await controller.completeOnboarding();
    } on Exception catch (error) {
      if (mounted) {
        showPrototypeMessage(
          context,
          error is TetcheApiException
              ? error.message
              : 'Could not finish setting up your profile. Try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = AppProvider.watch(context);
    final state = controller.state;
    return TetchePage(
      child: Column(
        children: [
          const FormTopBar(backTo: AppScreen.vibe, step: '5/5'),
          const Spacer(),
          AnimatedBuilder(
            animation: _sweep,
            builder: (context, _) => SizedBox(
              width: 238,
              height: 238,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  CustomPaint(
                    size: const Size.square(238),
                    painter: _LocationSweepPainter(
                      progress: _sweep.value,
                      locating: _locating,
                    ),
                  ),
                  PersonAvatar(tone: 2, size: 62, label: state.initials),
                ],
              ),
            ),
          ),
          const SizedBox(height: 28),
          const Text(
            "see who's around.",
            style: TextStyle(
              fontSize: 36,
              letterSpacing: -1.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            "Tetche uses your location to find people nearby. Your exact location stays private.",
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.muted, height: 1.45),
          ),
          const SizedBox(height: 24),
          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(child: _Rule('Private\nlocation')),
              Expanded(child: _Rule('Go invisible\nanytime')),
              Expanded(child: _Rule('Only while app\nis open')),
            ],
          ),
          const Spacer(),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            child: _locating
                ? Container(
                    key: const ValueKey('locating'),
                    width: double.infinity,
                    height: 56,
                    decoration: BoxDecoration(
                      color: AppColors.softCobalt,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: AppColors.cobalt,
                          ),
                        ),
                        SizedBox(width: 12),
                        Text(
                          'Setting up your profile…',
                          style: TextStyle(
                            color: AppColors.cobalt,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  )
                : PrimaryButton(
                    key: const ValueKey('allow'),
                    label: 'Allow while using tetche',
                    onPressed: _allowLocation,
                  ),
          ),
          if (controller.isLive)
            TextButton(
              onPressed: _locating ? null : () => _allowLocation(allow: false),
              child: const Text('Maybe later'),
            ),
        ],
      ),
    );
  }
}

class _LocationSweepPainter extends CustomPainter {
  const _LocationSweepPainter({required this.progress, required this.locating});

  final double progress;
  final bool locating;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2;
    final ringPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = AppColors.cobalt.withValues(alpha: .18);

    canvas.drawCircle(center, radius * .96, ringPaint);
    canvas.drawCircle(center, radius * .68, ringPaint);
    canvas.drawCircle(center, radius * .38, ringPaint);

    final start = (progress * math.pi * 2) - (math.pi / 2);
    final sweep = locating ? math.pi * .58 : math.pi * .42;
    final wedgePaint = Paint()
      ..style = PaintingStyle.fill
      ..color = AppColors.cobalt.withValues(alpha: locating ? .20 : .12);
    final path = Path()
      ..moveTo(center.dx, center.dy)
      ..arcTo(
        Rect.fromCircle(center: center, radius: radius * .94),
        start,
        sweep,
        false,
      )
      ..close();
    canvas.drawPath(path, wedgePaint);

    final glowAngle = start + sweep;
    final glow = Offset(
      center.dx + math.cos(glowAngle) * radius * .72,
      center.dy + math.sin(glowAngle) * radius * .72,
    );
    canvas.drawCircle(
      glow,
      locating ? 7 : 4,
      Paint()..color = AppColors.yellow.withValues(alpha: .78),
    );
  }

  @override
  bool shouldRepaint(covariant _LocationSweepPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.locating != locating;
}

class _Rule extends StatelessWidget {
  const _Rule(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Text(
    text,
    textAlign: TextAlign.center,
    style: const TextStyle(
      fontSize: 11,
      fontWeight: FontWeight.w700,
      height: 1.3,
    ),
  );
}
