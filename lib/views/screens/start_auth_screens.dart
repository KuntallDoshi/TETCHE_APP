import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:tetche/controllers/app_controller.dart';
import 'package:tetche/core/app_theme.dart';
import 'package:tetche/models/app_state.dart';
import 'package:tetche/models/person.dart';
import 'package:tetche/providers/app_provider.dart';
import 'package:tetche/services/tetche_api.dart';
import 'package:tetche/views/widgets/tetche_widgets.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  Timer? _advance;
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3600),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _pulse.stop();
      _pulse.value = 0;
    } else if (!_pulse.isAnimating) {
      _pulse.repeat();
    }
  }

  @override
  void initState() {
    super.initState();
    _advance = Timer(const Duration(seconds: 3), () {
      if (mounted && AppProvider.read(context).isLive) {
        AppProvider.read(context).finishSplash();
      }
    });
  }

  @override
  void dispose() {
    _advance?.cancel();
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.cobalt,
    body: SafeArea(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => AppProvider.read(context).finishSplash(),
        child: SizedBox.expand(
          child: AnimatedBuilder(
            animation: _pulse,
            builder: (context, _) {
              final phase = _pulse.value * math.pi * 2;
              final floatA = math.sin(phase);
              final floatB = math.sin(phase + 1.7);
              final floatC = math.sin(phase + 3.1);
              return Stack(
                alignment: Alignment.center,
                children: [
                  for (final ringOffset in [0.0, .5])
                    Builder(
                      builder: (context) {
                        final ringProgress = (_pulse.value + ringOffset) % 1.0;
                        final ringOpacity =
                            math.sin(ringProgress * math.pi) * .18;
                        return Transform.scale(
                          scale: .64 + (ringProgress * 1.12),
                          child: Opacity(
                            opacity: ringOpacity.clamp(0.0, 1.0),
                            child: Container(
                              width: 310,
                              height: 310,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: AppColors.white,
                                  width: 1.2,
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  Positioned(
                    left: 48 + (floatA * 5),
                    top: 120 - (floatB * 7),
                    child: const PersonAvatar(tone: 1, size: 58),
                  ),
                  Positioned(
                    right: 50 - (floatB * 5),
                    top: 190 + (floatC * 6),
                    child: const PersonAvatar(tone: 6, size: 48),
                  ),
                  Positioned(
                    left: 70 - (floatC * 6),
                    bottom: 180 + (floatA * 7),
                    child: const PersonAvatar(tone: 2, size: 45),
                  ),
                  Positioned(
                    right: 72 + (floatA * 6),
                    bottom: 145 - (floatB * 6),
                    child: const PersonAvatar(tone: 4, size: 56),
                  ),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0, end: 1),
                        duration: MediaQuery.disableAnimationsOf(context)
                            ? Duration.zero
                            : const Duration(milliseconds: 620),
                        curve: Curves.easeOutCubic,
                        child: const TetcheWordmark(width: 214, onDark: true),
                        builder: (_, value, logo) => Opacity(
                          opacity: value,
                          child: Transform.translate(
                            offset: Offset(0, (1 - value) * 12),
                            child: Transform.scale(
                              scale: (.88 + .12 * value) * (1 + floatA * .012),
                              child: logo,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'people around you, right now',
                        style: TextStyle(
                          color: AppColors.white.withValues(alpha: .88),
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  Positioned(
                    left: 24,
                    right: 24,
                    bottom: 38,
                    child: Column(
                      children: [
                        Container(
                          width: 128 + (floatA * 12),
                          height: 4,
                          decoration: BoxDecoration(
                            color: AppColors.yellow,
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'tap to start',
                          style: TextStyle(
                            color: AppColors.white,
                            fontWeight: FontWeight.w500,
                            letterSpacing: .35,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    ),
  );
}

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});
  @override
  Widget build(BuildContext context) => TetchePage(
    padding: EdgeInsets.zero,
    child: Column(
      children: [
        Expanded(
          flex: 5,
          child: Container(
            color: AppColors.canvas,
            child: const _WelcomeOrbitScene(),
          ),
        ),
        Expanded(
          flex: 6,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 28, 22, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(text: "see who's\n"),
                      TextSpan(
                        text: 'around.',
                        style: TextStyle(color: AppColors.cobalt),
                      ),
                    ],
                  ),
                  style: TextStyle(
                    fontSize: 44,
                    height: .92,
                    letterSpacing: -2,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Profiles stay private. Send a chat request to talk, or become mates to unlock each other’s feed.',
                  style: TextStyle(color: AppColors.muted, height: 1.45),
                ),
                const Spacer(),
                PrimaryButton(
                  label: 'Get started',
                  onPressed: () =>
                      AppProvider.read(context).go(AppScreen.phone),
                ),
                TextButton(
                  onPressed: () =>
                      AppProvider.read(context).go(AppScreen.phone),
                  child: const Center(
                    child: Text(
                      'I already have an account',
                      style: TextStyle(
                        color: AppColors.ink,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                const Center(
                  child: Text(
                    'By continuing you agree to the Terms and Privacy Policy. 18+ only.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 10, color: AppColors.muted),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}

class _WelcomeOrbitScene extends StatefulWidget {
  const _WelcomeOrbitScene();

  @override
  State<_WelcomeOrbitScene> createState() => _WelcomeOrbitSceneState();
}

class _WelcomeOrbitSceneState extends State<_WelcomeOrbitScene>
    with SingleTickerProviderStateMixin {
  late final AnimationController _reveal = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1050),
  )..forward();

  static const _people = [
    Person(
      id: 'rk',
      name: 'Riya',
      age: 22,
      distance: '120 m',
      tone: 1,
      x: .09,
      y: .15,
    ),
    Person(
      id: 'mj',
      name: 'Meera',
      age: 23,
      distance: '',
      tone: 4,
      x: .41,
      y: .06,
    ),
    Person(
      id: 'ks',
      name: 'Kabir',
      age: 24,
      distance: '300 m',
      tone: 6,
      x: .70,
      y: .13,
    ),
    Person(
      id: 'an',
      name: 'Ananya',
      age: 21,
      distance: '80 m',
      tone: 2,
      x: .07,
      y: .65,
    ),
    Person(
      id: 'do',
      name: 'Dev',
      age: 23,
      distance: '600 m',
      tone: 5,
      x: .70,
      y: .62,
    ),
  ];

  @override
  void dispose() {
    _reveal.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => AnimatedBuilder(
      animation: _reveal,
      builder: (context, _) => Stack(
        clipBehavior: Clip.hardEdge,
        children: [
          for (final diameter in [170.0, 310.0, 480.0])
            Center(
              child: Transform.scale(
                scale:
                    .86 + (.14 * Curves.easeOutCubic.transform(_reveal.value)),
                child: Container(
                  width: diameter,
                  height: diameter,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: AppColors.cobalt.withValues(alpha: .10),
                    ),
                  ),
                ),
              ),
            ),
          Center(
            child: Transform.scale(
              scale: .70 + (.30 * Curves.easeOutBack.transform(_reveal.value)),
              child: Container(
                width: 82,
                height: 82,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.cobalt,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.cobalt.withValues(alpha: .15),
                      blurRadius: 24,
                      spreadRadius: 7,
                    ),
                  ],
                ),
                child: const Text(
                  'e',
                  style: TextStyle(
                    color: AppColors.yellow,
                    fontSize: 42,
                    height: .9,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ),
          for (var index = 0; index < _people.length; index++)
            _person(
              box,
              _people[index],
              index,
              showLabel: !AppProvider.read(context).isLive,
            ),
        ],
      ),
    ),
  );

  Widget _person(
    BoxConstraints box,
    Person person,
    int index, {
    required bool showLabel,
  }) {
    final progress = Curves.easeOutBack.transform(
      ((_reveal.value - (index * .08)) / .62).clamp(0, 1),
    );
    final label = person.distance.isEmpty
        ? person.initials
        : '${person.initials} · ${person.distance}';
    return Positioned(
      left: person.x * box.maxWidth,
      top: person.y * box.maxHeight,
      child: Opacity(
        opacity: progress.clamp(0, 1),
        child: Transform.scale(
          scale: .72 + (.28 * progress),
          child: PersonAvatar(
            person: person,
            size: 58,
            label: label,
            showLabel: showLabel,
          ),
        ),
      ),
    );
  }
}

class PhoneScreen extends StatefulWidget {
  const PhoneScreen({super.key});

  @override
  State<PhoneScreen> createState() => _PhoneScreenState();
}

class _PhoneScreenState extends State<PhoneScreen> {
  final _phone = TextEditingController();
  final _focus = FocusNode();
  bool _seeded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_seeded) return;
    _seeded = true;
    _phone.text = AppProvider.read(context).state.phone;
    _focus.addListener(_onFocusChanged);
  }

  void _onFocusChanged() => setState(() {});

  @override
  void dispose() {
    _focus
      ..removeListener(_onFocusChanged)
      ..dispose();
    _phone.dispose();
    super.dispose();
  }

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
                const FormTopBar(backTo: AppScreen.welcome),
                const PageTitle(
                  "what's your\nnumber?",
                  copy:
                      "We'll text you a 6-digit code. Your number is never shown to anyone.",
                ),
                const FieldLabel('Mobile number'),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  height: 64,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: BoxDecoration(
                    color: AppColors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: _focus.hasFocus
                          ? AppColors.cobalt
                          : AppColors.line,
                      width: _focus.hasFocus ? 2 : 1.4,
                    ),
                    boxShadow: _focus.hasFocus
                        ? [
                            BoxShadow(
                              color: AppColors.cobalt.withValues(alpha: .10),
                              blurRadius: 0,
                              spreadRadius: 6,
                            ),
                          ]
                        : null,
                  ),
                  child: Row(
                    children: [
                      const Text('🇮🇳', style: TextStyle(fontSize: 24)),
                      const SizedBox(width: 9),
                      const Text(
                        '+91',
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Container(width: 1.5, height: 28, color: AppColors.line),
                      const SizedBox(width: 14),
                      Expanded(
                        child: TextField(
                          controller: _phone,
                          focusNode: _focus,
                          keyboardType: TextInputType.phone,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(10),
                          ],
                          onChanged: controller.setPhone,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            letterSpacing: .5,
                          ),
                          decoration: const InputDecoration(
                            hintText: '98765 43210',
                            filled: false,
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            contentPadding: EdgeInsets.zero,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: TweenAnimationBuilder<double>(
                    duration: const Duration(milliseconds: 260),
                    curve: Curves.easeOutCubic,
                    tween: Tween(end: state.phone.length / 10),
                    builder: (context, value, _) => LinearProgressIndicator(
                      value: value,
                      minHeight: 4,
                      color: AppColors.yellow,
                      backgroundColor: AppColors.softCobalt,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const _InfoStrip(
                  icon: Icons.verified_user_outlined,
                  text:
                      'One number, one account. It keeps tetche free of fake profiles.',
                ),
                if (!controller.isLive)
                  const Padding(
                    padding: EdgeInsets.only(top: 12),
                    child: Text(
                      'Lost access later? Add a recovery email from your profile.',
                      style: TextStyle(fontSize: 11, color: AppColors.muted),
                    ),
                  ),
                const Spacer(),
                PrimaryButton(
                  label: controller.authBusy ? 'Sending…' : 'Send code',
                  enabled: state.phone.length == 10 && !controller.authBusy,
                  onPressed: () async {
                    _focus.unfocus();
                    try {
                      final result = await controller.requestOtp();
                      if (mounted && result == OtpRequestStatus.blocked) {
                        final minutes =
                            controller.otpBlockRemaining.inMinutes + 1;
                        showPrototypeMessage(
                          this.context,
                          'Too many OTP requests. Try again in $minutes min.',
                        );
                      }
                    } on TetcheApiException catch (error) {
                      if (mounted)
                        showPrototypeMessage(this.context, error.message);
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
}

class OtpScreen extends StatefulWidget {
  const OtpScreen({super.key});

  @override
  State<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends State<OtpScreen> {
  Timer? timer;
  int seconds = 28;
  final _code = TextEditingController();
  final _focus = FocusNode();
  _OtpPhase _phase = _OtpPhase.idle;
  String? _verificationError;
  bool _seeded = false;

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  void _startTimer() {
    timer?.cancel();
    timer = Timer.periodic(const Duration(seconds: 1), (currentTimer) {
      if (!mounted) return;
      if (seconds <= 1) {
        currentTimer.cancel();
        setState(() => seconds = 0);
      } else {
        setState(() => seconds--);
      }
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    _code.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_seeded) return;
    _seeded = true;
    _code.text = AppProvider.read(context).state.otp;
  }

  void _onCodeChanged(String value) {
    final controller = AppProvider.read(context);
    controller.setOtp(value);
    if (_verificationError != null) {
      setState(() => _verificationError = null);
    }
    if (value.length < 6 && _phase != _OtpPhase.idle) {
      setState(() => _phase = _OtpPhase.idle);
    }
    if (value.length == 6 && _phase == _OtpPhase.idle) _verify();
  }

  Future<void> _verify() async {
    final controller = AppProvider.read(context);
    if (_phase != _OtpPhase.idle || controller.authBusy) return;
    setState(() {
      _phase = _OtpPhase.verifying;
      _verificationError = null;
    });
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    _focus.unfocus();
    try {
      if (!controller.isLive) {
        await Future<void>.delayed(const Duration(milliseconds: 1050));
      }
      if (!mounted || _code.text.length != 6) return;
      await controller.verifyOtp(
        () async {
          if (!mounted) return;
          setState(() => _phase = _OtpPhase.success);
          if (!reduceMotion) {
            await Future<void>.delayed(const Duration(milliseconds: 400));
          }
        },
        onFirebaseVerified: () {
          if (mounted) setState(() => _phase = _OtpPhase.confirming);
        },
      );
    } on TetcheApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _phase = _OtpPhase.idle;
        _verificationError = error.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = AppProvider.watch(context);
    final state = controller.state;
    return TetchePage(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const FormTopBar(backTo: AppScreen.phone),
          PageTitle(
            'enter the\ncode.',
            copy:
                'Sent to +91 ${state.phone.isEmpty ? '98765 43210' : state.phone} · Edit',
          ),
          GestureDetector(
            onTap: _focus.requestFocus,
            child: SizedBox(
              height: 68,
              child: Stack(
                children: [
                  Row(
                    children: List.generate(6, (index) {
                      final filled = index < state.otp.length;
                      final active =
                          _phase == _OtpPhase.idle &&
                          index == state.otp.length.clamp(0, 5);
                      final success = _phase == _OtpPhase.success;
                      return Expanded(
                        child: Padding(
                          padding: EdgeInsets.only(right: index == 5 ? 0 : 8),
                          child: TweenAnimationBuilder<double>(
                            key: ValueKey(
                              '$index-${filled ? state.otp[index] : ''}',
                            ),
                            duration: const Duration(milliseconds: 180),
                            curve: Curves.easeOutBack,
                            tween: Tween(begin: filled ? .82 : 1, end: 1),
                            builder: (context, scale, child) =>
                                Transform.scale(scale: scale, child: child),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 220),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: success
                                    ? const Color(0xFFEAF7F1)
                                    : filled
                                    ? AppColors.softCobalt
                                    : AppColors.white,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: success
                                      ? const Color(0xFF20845D)
                                      : filled
                                      ? AppColors.ink
                                      : active
                                      ? AppColors.cobalt
                                      : AppColors.line,
                                  width: (filled || active || success)
                                      ? 2
                                      : 1.5,
                                ),
                                boxShadow: active
                                    ? [
                                        BoxShadow(
                                          color: AppColors.cobalt.withValues(
                                            alpha: .09,
                                          ),
                                          blurRadius: 16,
                                          spreadRadius: 2,
                                        ),
                                      ]
                                    : null,
                              ),
                              child: Text(
                                filled ? state.otp[index] : '',
                                style: const TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                  Positioned.fill(
                    child: Opacity(
                      opacity: .01,
                      child: TextField(
                        controller: _code,
                        readOnly:
                            _phase != _OtpPhase.idle || controller.authBusy,
                        autofillHints: const [AutofillHints.oneTimeCode],
                        focusNode: _focus,
                        autofocus: true,
                        showCursor: false,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(6),
                        ],
                        onChanged: _onCodeChanged,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            child: _phase == _OtpPhase.idle
                ? Padding(
                    key: const ValueKey('resend'),
                    padding: const EdgeInsets.only(top: 12),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          "Didn't get it?",
                          style: TextStyle(color: AppColors.muted),
                        ),
                        TextButton(
                          onPressed: seconds == 0 && !controller.authBusy
                              ? () async {
                                  try {
                                    final result = await controller
                                        .requestOtp();
                                    if (!mounted) return;
                                    if (result == OtpRequestStatus.sent) {
                                      _code.clear();
                                      setState(() => seconds = 28);
                                      _startTimer();
                                      showPrototypeMessage(
                                        this.context,
                                        'A new code was sent',
                                      );
                                    } else {
                                      final minutes =
                                          controller
                                              .otpBlockRemaining
                                              .inMinutes +
                                          1;
                                      showPrototypeMessage(
                                        this.context,
                                        'OTP temporarily blocked. Try again in $minutes min.',
                                      );
                                    }
                                  } on TetcheApiException catch (error) {
                                    if (mounted) {
                                      showPrototypeMessage(
                                        this.context,
                                        error.message,
                                      );
                                    }
                                  }
                                }
                              : null,
                          child: Text(
                            seconds == 0
                                ? 'Resend code'
                                : 'Resend in 0:${seconds.toString().padLeft(2, '0')}',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                  )
                : Padding(
                    key: ValueKey(_phase),
                    padding: const EdgeInsets.only(top: 22),
                    child: Row(
                      children: [
                        if (_phase != _OtpPhase.success)
                          const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.5,
                              color: AppColors.cobalt,
                            ),
                          )
                        else
                          const Icon(
                            Icons.check_circle_outline_rounded,
                            color: Color(0xFF20845D),
                            size: 22,
                          ),
                        const SizedBox(width: 10),
                        Text(
                          switch (_phase) {
                            _OtpPhase.confirming => 'Confirming with Tetche…',
                            _OtpPhase.success => "Verified. You're in.",
                            _ => 'Checking your code…',
                          },
                          style: TextStyle(
                            color: _phase == _OtpPhase.success
                                ? const Color(0xFF20845D)
                                : AppColors.cobalt,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
          const Spacer(),
          if (_verificationError case final String error)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  error,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            ),
          PrimaryButton(
            label: _verificationError == null ? 'Verify' : 'Try again',
            enabled:
                state.otp.length == 6 &&
                _phase == _OtpPhase.idle &&
                !controller.authBusy,
            onPressed: _verify,
          ),
        ],
      ),
    );
  }
}

enum _OtpPhase { idle, verifying, confirming, success }

class _InfoStrip extends StatelessWidget {
  const _InfoStrip({required this.icon, required this.text});
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: AppColors.softCobalt,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Row(
      children: [
        Icon(icon, color: AppColors.cobalt, size: 20),
        const SizedBox(width: 11),
        Expanded(
          child: Text(text, style: const TextStyle(fontSize: 12, height: 1.35)),
        ),
      ],
    ),
  );
}
