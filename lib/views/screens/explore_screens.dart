import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:tetche/core/app_theme.dart';
import 'package:tetche/models/app_state.dart';
import 'package:tetche/models/person.dart';
import 'package:tetche/providers/app_provider.dart';
import 'package:tetche/services/tetche_api.dart';
import 'package:tetche/views/widgets/tetche_widgets.dart';

class ExploreScreen extends StatefulWidget {
  const ExploreScreen({super.key});
  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen>
    with WidgetsBindingObserver {
  int _refreshToken = 0;
  Timer? _presence;
  bool _active = false;
  late AppLifecycleState _lifecycle;

  @override
  void initState() {
    super.initState();
    final binding = WidgetsBinding.instance;
    _lifecycle = binding.lifecycleState ?? AppLifecycleState.resumed;
    binding.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final controller = AppProvider.watch(context);
    final active =
        controller.isLive && controller.state.screen == AppScreen.explore;
    if (active == _active) return;
    _active = active;
    _scheduleNearby();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _lifecycle = state;
    _scheduleNearby();
  }

  void _scheduleNearby() {
    _presence?.cancel();
    if (!_active || _lifecycle != AppLifecycleState.resumed) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _active && _lifecycle == AppLifecycleState.resumed) {
        AppProvider.read(context).refreshNearby();
      }
    });
    _presence = Timer.periodic(const Duration(seconds: 120), (_) {
      AppProvider.read(context).refreshNearby();
    });
  }

  @override
  void dispose() {
    _presence?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = AppProvider.watch(context);
    final state = controller.state;
    final nearby = controller.isLive ? controller.nearbyPeople : people;
    return TetcheBody(
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                height: 38,
                padding: const EdgeInsets.symmetric(horizontal: 11),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.cobalt,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: const TetcheWordmark(width: 78, onDark: true),
              ),
              Row(
                children: [
                  if (!controller.isLive)
                    RoundIconButton(
                      icon: Icons.bolt_rounded,
                      onPressed: () => _showDelulu(context),
                    ),
                  if (!controller.isLive) const SizedBox(width: 7),
                  RoundIconButton(
                    icon: state.visible
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                    onPressed: () async {
                      try {
                        await controller.toggleVisible();
                      } on TetcheApiException catch (error) {
                        if (mounted) {
                          showPrototypeMessage(this.context, error.message);
                        }
                      }
                    },
                    background: state.visible ? AppColors.white : AppColors.ink,
                    foreground: state.visible
                        ? AppColors.ink
                        : AppColors.yellow,
                  ),
                  const SizedBox(width: 7),
                  RoundIconButton(
                    icon: Icons.notifications_none_rounded,
                    dot: state.hasUnreadNotifications,
                    onPressed: () {
                      controller.markNotificationsRead();
                      if (controller.isLive) {
                        controller.go(AppScreen.requests);
                      } else {
                        _showNotifications(context);
                      }
                    },
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            controller.isLive
                ? 'People nearby'
                : '${people.length + 16} around you',
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              letterSpacing: -.7,
            ),
          ),
          if (controller.isLive)
            Text(
              controller.nearbyError ??
                  (controller.nearbyBusy
                      ? 'Looking nearby…'
                      : nearby.isEmpty
                      ? controller.nearbyLoaded
                            ? 'Nobody nearby right now.'
                            : 'Tap Ripple to look around.'
                      : '${nearby.length} nearby'),
              style: const TextStyle(fontSize: 13, color: AppColors.muted),
            ),
          const SizedBox(height: 8),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 320),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            transitionBuilder: (child, animation) => SizeTransition(
              sizeFactor: animation,
              axisAlignment: -1,
              child: FadeTransition(
                opacity: animation,
                child: SlideTransition(
                  position: Tween(
                    begin: const Offset(0, -.18),
                    end: Offset.zero,
                  ).animate(animation),
                  child: child,
                ),
              ),
            ),
            child: state.visible
                ? const SizedBox(key: ValueKey('visible-status'))
                : Container(
                    key: const ValueKey('invisible-status'),
                    width: double.infinity,
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 15,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.ink,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Row(
                      children: [
                        DecoratedBox(
                          decoration: BoxDecoration(
                            color: AppColors.yellow,
                            shape: BoxShape.circle,
                          ),
                          child: SizedBox(width: 8, height: 8),
                        ),
                        SizedBox(width: 11),
                        Expanded(
                          child: Text(
                            'You’re invisible. You can still look around; nobody sees you.',
                            style: TextStyle(
                              color: AppColors.white,
                              fontSize: 12,
                              height: 1.3,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
          Expanded(
            child: _TrailField(
              visible: state.visible,
              initials: state.initials,
              refreshToken: _refreshToken,
              people: nearby,
              photo: controller.profilePhoto != null
                  ? MemoryImage(controller.profilePhoto!)
                  : null,
              photoUrl: controller.avatarUrl,
              showOverflow: !controller.isLive,
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                FilledButton.icon(
                  onPressed: controller.nearbyBusy
                      ? null
                      : () async {
                          if (controller.isLive) {
                            await controller.refreshNearby(prompt: true);
                            if (mounted && controller.nearbyError == null) {
                              setState(() => _refreshToken++);
                            }
                            return;
                          }
                          setState(() => _refreshToken++);
                          showPrototypeMessage(context, 'Nearby refreshed');
                        },
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.cobalt,
                    foregroundColor: AppColors.white,
                    shape: const StadiumBorder(),
                  ),
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: const Text(
                    'Ripple',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
                if (nearby.isNotEmpty)
                  const Text(
                    'tap someone to peek',
                    style: TextStyle(fontSize: 11, color: AppColors.muted),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showNotifications(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'notifications',
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 12),
              const ListTile(
                contentPadding: EdgeInsets.zero,
                leading: CircleAvatar(
                  backgroundColor: AppColors.softYellow,
                  child: Icon(Icons.favorite_rounded, color: AppColors.ink),
                ),
                title: Text('A. sent you a chat request'),
                subtitle: Text('5 minutes ago'),
              ),
              const ListTile(
                contentPadding: EdgeInsets.zero,
                leading: CircleAvatar(
                  backgroundColor: AppColors.softCobalt,
                  child: Icon(
                    Icons.chat_bubble_rounded,
                    color: AppColors.cobalt,
                  ),
                ),
                title: Text('R. sent a message'),
                subtitle: Text('“coffee this week?”'),
              ),
              PrimaryButton(
                label: 'Open requests',
                onPressed: () {
                  Navigator.pop(sheetContext);
                  AppProvider.read(context).go(AppScreen.requests);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showDelulu(BuildContext context) {
    const shortcuts = [
      ('Coffee now?', Icons.coffee_outlined),
      ('Quick walk?', Icons.directions_walk_rounded),
      ('5-min call?', Icons.call_outlined),
      ('Send a snap', Icons.camera_alt_outlined),
    ];
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'delulu',
                style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 4),
              const Text(
                'Send an instant shortcut to someone nearby.',
                style: TextStyle(color: AppColors.muted),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 9,
                runSpacing: 9,
                children: shortcuts
                    .map(
                      (shortcut) => ActionChip(
                        avatar: Icon(shortcut.$2, size: 17),
                        label: Text(shortcut.$1),
                        onPressed: () {
                          Navigator.pop(sheetContext);
                          showPrototypeMessage(
                            context,
                            '${shortcut.$1} sent as a Delulu',
                          );
                        },
                      ),
                    )
                    .toList(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TrailField extends StatefulWidget {
  const _TrailField({
    required this.visible,
    required this.initials,
    required this.refreshToken,
    required this.people,
    required this.photo,
    required this.photoUrl,
    required this.showOverflow,
  });
  final bool visible;
  final String initials;
  final int refreshToken;
  final List<Person> people;
  final ImageProvider? photo;
  final String? photoUrl;
  final bool showOverflow;

  @override
  State<_TrailField> createState() => _TrailFieldState();
}

class _TrailFieldState extends State<_TrailField>
    with TickerProviderStateMixin {
  late final AnimationController _motion = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 22),
  );
  late final AnimationController _burst = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );
  late final AnimationController _entrance = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..forward();
  late final AnimationController _reflow = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 820),
  )..value = 1;
  late final AnimationController _visibility = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
  );

  bool _reduceMotion = false;
  late int _layoutSeed;
  late int _previousLayoutSeed;

  @override
  void initState() {
    super.initState();
    _layoutSeed = _seedFor(widget.refreshToken);
    _previousLayoutSeed = _layoutSeed;
    _visibility.value = widget.visible ? 1 : 0;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (_reduceMotion == reduceMotion && _motion.isAnimating) return;
    _reduceMotion = reduceMotion;
    _syncMotion();
  }

  @override
  void didUpdateWidget(covariant _TrailField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.visible != widget.visible) {
      _syncMotion();
      if (_reduceMotion) {
        _visibility.value = widget.visible ? 1 : 0;
      } else if (widget.visible) {
        _visibility.forward();
      } else {
        _visibility.reverse();
      }
    }
    if (oldWidget.refreshToken != widget.refreshToken) {
      refresh();
    }
  }

  void _syncMotion() {
    if (_reduceMotion) {
      _motion.stop();
    } else if (!_motion.isAnimating) {
      _motion.repeat();
    }
  }

  void refresh() {
    if (_reduceMotion) return;
    _previousLayoutSeed = _layoutSeed;
    _layoutSeed = _seedFor(widget.refreshToken);
    _reflow.forward(from: 0);
    _burst.forward(from: 0);
    if (!_motion.isAnimating) _motion.repeat();
  }

  int _seedFor(int refreshToken) => 7 + (refreshToken * 17);

  @override
  void dispose() {
    _motion.dispose();
    _burst.dispose();
    _entrance.dispose();
    _reflow.dispose();
    _visibility.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final size = Size(box.maxWidth, box.maxHeight);
      final paths = _buildTrails(size);
      return Container(
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(28),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(28),
          child: AnimatedBuilder(
            animation: Listenable.merge([
              _motion,
              _burst,
              _entrance,
              _reflow,
              _visibility,
            ]),
            builder: (context, _) => Stack(
              clipBehavior: Clip.hardEdge,
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: _TrailPainter(
                      trails: paths,
                      progress: _motion.value,
                      burst: Curves.easeOutCubic.transform(_burst.value),
                    ),
                  ),
                ),
                Positioned(
                  left: (size.width - 64) / 2,
                  top: (size.height - 64) / 2,
                  child: Transform.scale(
                    scale:
                        .70 +
                        (Curves.easeOutBack.transform(_entrance.value) * .30),
                    child: _selfAvatar(size: 64, visibility: _visibility.value),
                  ),
                ),
                for (var index = 0; index < widget.people.length; index++)
                  _trailPerson(
                    context,
                    person: widget.people[index],
                    trails: paths,
                    index: index,
                    entrance: Curves.easeOutBack.transform(
                      ((_entrance.value - (index * .07)) / .65).clamp(0, 1),
                    ),
                  ),
                if (widget.showOverflow)
                  const Positioned(
                    right: 6,
                    bottom: 24,
                    child: CircleAvatar(
                      radius: 22,
                      backgroundColor: AppColors.ink,
                      child: Text(
                        '+16',
                        style: TextStyle(
                          color: AppColors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    },
  );

  Widget _selfAvatar({required double size, required double visibility}) {
    final solidProgress = Curves.easeOutBack.transform(visibility);
    final transition = math.sin(visibility * math.pi);
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: Size.square(size - 8),
            painter: const _DashedCirclePainter(color: AppColors.muted),
          ),
          Text(
            widget.initials,
            style: TextStyle(
              color: AppColors.muted.withValues(alpha: 1 - visibility),
              fontWeight: FontWeight.w800,
            ),
          ),
          Opacity(
            opacity: visibility.clamp(0.0, 1.0),
            child: Transform.scale(
              scale: .72 + (.28 * solidProgress),
              child: PersonAvatar(
                tone: 2,
                size: size - 8,
                label: widget.initials,
                photo: widget.photo,
                photoUrl: widget.photoUrl,
              ),
            ),
          ),
          if (transition > .01)
            Transform.rotate(
              angle: visibility * math.pi,
              child: CustomPaint(
                size: Size.square(size),
                painter: _SegmentedRingPainter(progress: transition),
              ),
            ),
        ],
      ),
    );
  }

  Widget _trailPerson(
    BuildContext context, {
    required Person person,
    required List<Path> trails,
    required int index,
    required double entrance,
  }) {
    final safeEntrance = entrance.clamp(0.0, 1.0);
    final previous = _positionFor(trails, index, _previousLayoutSeed);
    final next = _positionFor(trails, index, _layoutSeed);
    final reflow = _reduceMotion
        ? 1.0
        : Curves.easeInOutCubicEmphasized.transform(_reflow.value);
    final point = Offset.lerp(previous.$1, next.$1, reflow)!;
    final progress = next.$2;
    final edgeFade = (math.sin(progress * math.pi) * 1.35).clamp(0.0, 1.0);
    final bob = math.sin((_motion.value * math.pi * 2) + index) * 2.5;
    final lift = -math.sin(reflow * math.pi) * (16 + ((index % 3) * 5));
    return Positioned(
      left: point.dx - 27,
      top: point.dy - 27 + bob + lift,
      child: Opacity(
        opacity: (edgeFade * safeEntrance).clamp(0.0, 1.0),
        child: Transform.rotate(
          angle: math.sin(reflow * math.pi) * (index.isEven ? .06 : -.06),
          child: Transform.scale(
            scale: (.72 + (.28 * safeEntrance)) * (.94 + (.06 * edgeFade)),
            child: GestureDetector(
              onTap: () => AppProvider.read(context).chooseProfile(person.id),
              child: PersonAvatar(person: person, size: 52),
            ),
          ),
        ),
      ),
    );
  }

  (Offset, double) _positionFor(List<Path> trails, int index, int seed) {
    final trail = trails[(index + seed.abs()) % trails.length];
    final metric = trail.computeMetrics().first;
    final cycles = index.isEven ? 1.0 : 1.5;
    final seededPhase = ((index * 173) + (seed * 97)).abs() % 1000 / 1000;
    final forwardProgress = ((_motion.value * cycles) + seededPhase) % 1;
    final progress = index.isOdd ? 1 - forwardProgress : forwardProgress;
    final point = metric
        .getTangentForOffset(metric.length * progress)!
        .position;
    return (point, progress);
  }

  List<Path> _buildTrails(Size size) {
    final width = size.width;
    final height = size.height;
    return [
      Path()
        ..moveTo(-60, height * .12)
        ..cubicTo(
          width * .22,
          height * .02,
          width * .70,
          height * .23,
          width + 60,
          height * .11,
        ),
      Path()
        ..moveTo(-60, height * .30)
        ..cubicTo(
          width * .20,
          height * .42,
          width * .72,
          height * .18,
          width + 60,
          height * .31,
        ),
      Path()
        ..moveTo(-60, height * .49)
        ..cubicTo(
          width * .26,
          height * .39,
          width * .74,
          height * .60,
          width + 60,
          height * .48,
        ),
      Path()
        ..moveTo(-60, height * .67)
        ..cubicTo(
          width * .25,
          height * .78,
          width * .70,
          height * .55,
          width + 60,
          height * .68,
        ),
      Path()
        ..moveTo(-60, height * .86)
        ..cubicTo(
          width * .22,
          height * .75,
          width * .72,
          height * .96,
          width + 60,
          height * .84,
        ),
    ];
  }
}

class _DashedCirclePainter extends CustomPainter {
  const _DashedCirclePainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = (size.shortestSide / 2) - 1;
    canvas.drawCircle(center, radius, Paint()..color = AppColors.canvas);
    final stroke = Paint()
      ..color = color.withValues(alpha: .72)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final bounds = Rect.fromCircle(center: center, radius: radius);
    const segments = 12;
    const sweep = math.pi / 13;
    for (var index = 0; index < segments; index++) {
      canvas.drawArc(
        bounds,
        (math.pi * 2 / segments) * index,
        sweep,
        false,
        stroke,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _DashedCirclePainter oldDelegate) =>
      color != oldDelegate.color;
}

class _SegmentedRingPainter extends CustomPainter {
  const _SegmentedRingPainter({required this.progress});
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = (size.shortestSide / 2) - 3;
    final bounds = Rect.fromCircle(center: center, radius: radius);
    final stroke = Paint()
      ..color = AppColors.white.withValues(alpha: progress.clamp(0.0, 1.0))
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.square
      ..strokeWidth = 5;
    const segments = 10;
    const sweep = math.pi / 12;
    for (var index = 0; index < segments; index++) {
      canvas.drawArc(
        bounds,
        (math.pi * 2 / segments) * index,
        sweep,
        false,
        stroke,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _SegmentedRingPainter oldDelegate) =>
      progress != oldDelegate.progress;
}

class _TrailPainter extends CustomPainter {
  const _TrailPainter({
    required this.trails,
    required this.progress,
    required this.burst,
  });
  final List<Path> trails;
  final double progress;
  final double burst;

  @override
  void paint(Canvas canvas, Size size) {
    final linePaint = Paint()
      ..color = AppColors.cobalt.withValues(alpha: .13)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    final dotPaint = Paint()..color = AppColors.cobalt.withValues(alpha: .26);
    final glowPaint = Paint()..color = AppColors.yellow.withValues(alpha: .28);

    for (var lane = 0; lane < trails.length; lane++) {
      final trail = trails[lane];
      canvas.drawPath(trail, linePaint);
      final metric = trail.computeMetrics().first;
      for (double offset = 8; offset < metric.length; offset += 24) {
        final point = metric.getTangentForOffset(offset)?.position;
        if (point != null) canvas.drawCircle(point, 1.35, dotPaint);
      }
      final pulseOffset = metric.length * ((progress + (lane * .19)) % 1);
      final pulse = metric.getTangentForOffset(pulseOffset)?.position;
      if (pulse != null) {
        canvas.drawCircle(pulse, 7, glowPaint);
        canvas.drawCircle(pulse, 2.4, Paint()..color = AppColors.cobalt);
      }
      if (burst > 0 && burst < 1) {
        final burstPoint = metric
            .getTangentForOffset(metric.length * burst)
            ?.position;
        if (burstPoint != null) {
          canvas.drawCircle(
            burstPoint,
            5 + (8 * (1 - burst)),
            Paint()..color = AppColors.yellow.withValues(alpha: 1 - burst),
          );
          canvas.drawCircle(burstPoint, 2.6, Paint()..color = AppColors.cobalt);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _TrailPainter oldDelegate) =>
      progress != oldDelegate.progress ||
      burst != oldDelegate.burst ||
      trails != oldDelegate.trails;
}

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final controller = AppProvider.watch(context);
    final state = controller.state;
    final profile = personById(state.profileId);
    final chatAccess = state.chatAccessIds.contains(profile.id);
    final mateAccess = state.mateAccessIds.contains(profile.id);
    final photoAccess = chatAccess || mateAccess;
    final chatPending = state.chatRequestIds.contains(profile.id);
    final matePending = state.mateRequestIds.contains(profile.id);
    final inOrbit = state.orbitIds.contains(profile.id);
    return TetchePage(
      padding: EdgeInsets.zero,
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          SizedBox(
            height: 320,
            child: Container(
              color: AppColors.softYellow,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: PageView(
                      physics: const BouncingScrollPhysics(),
                      children: [
                        _profilePhoto(
                          profile,
                          AppColors.softYellow,
                          238,
                          photoAccess,
                        ),
                        _profilePhoto(
                          profile,
                          AppColors.softCobalt,
                          226,
                          photoAccess,
                        ),
                        _profilePhoto(
                          profile,
                          AppColors.canvas,
                          216,
                          photoAccess,
                        ),
                      ],
                    ),
                  ),
                  Positioned(
                    top: 16,
                    left: 16,
                    child: RoundIconButton(
                      icon: Icons.arrow_back_rounded,
                      onPressed: () => controller.go(AppScreen.explore),
                    ),
                  ),
                  Positioned(
                    top: 16,
                    right: 16,
                    child: RoundIconButton(
                      icon: Icons.more_horiz_rounded,
                      onPressed: () => _showSafetyActions(context),
                    ),
                  ),
                  Positioned(
                    left: 20,
                    right: 20,
                    bottom: 18,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${profile.initials} ${profile.age}',
                          style: const TextStyle(
                            fontSize: 36,
                            fontWeight: FontWeight.w800,
                            color: AppColors.white,
                            shadows: [
                              Shadow(blurRadius: 12, color: AppColors.ink),
                            ],
                          ),
                        ),
                        Wrap(
                          spacing: 7,
                          children: [
                            _meta(
                              Icons.near_me_outlined,
                              '${profile.distance} away',
                            ),
                            _meta(
                              Icons.verified_user_outlined,
                              'Verified number',
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'filter coffee > everything. sketching on weekends.',
                  style: TextStyle(
                    fontSize: 17,
                    height: 1.35,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 13),
                Container(
                  margin: const EdgeInsets.only(top: 13),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.softCobalt,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.lock_outline_rounded,
                        size: 18,
                        color: AppColors.cobalt,
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          mateAccess
                              ? 'Mate access is active. Chat, profile photo and private feed are unlocked.'
                              : chatAccess
                              ? 'Chat access is active. The private feed stays locked until a mate request is accepted.'
                              : 'This profile is private. Chat and mate access are accepted separately.',
                          style: const TextStyle(fontSize: 11, height: 1.35),
                        ),
                      ),
                    ],
                  ),
                ),
                const FieldLabel('Photos'),
                mateAccess
                    ? GridView.count(
                        primary: false,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        crossAxisCount: 3,
                        mainAxisSpacing: 7,
                        crossAxisSpacing: 7,
                        padding: EdgeInsets.zero,
                        children: List.generate(
                          6,
                          (index) => Container(
                            decoration: BoxDecoration(
                              color: index.isEven
                                  ? AppColors.softYellow
                                  : AppColors.canvas,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              index.isEven
                                  ? Icons.landscape_outlined
                                  : Icons.auto_awesome_outlined,
                              color: index.isEven
                                  ? AppColors.ink
                                  : AppColors.cobalt,
                            ),
                          ),
                        ),
                      )
                    : Container(
                        padding: const EdgeInsets.all(18),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: AppColors.canvas,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: const Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.lock_outline_rounded, size: 28),
                            SizedBox(height: 7),
                            Text(
                              'Mate access required',
                              style: TextStyle(fontWeight: FontWeight.w800),
                            ),
                          ],
                        ),
                      ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    _privacyAction(
                      icon: Icons.chat_bubble_outline_rounded,
                      label: chatAccess
                          ? 'Chat'
                          : chatPending
                          ? 'Chat sent'
                          : 'Chat request',
                      active: chatAccess || chatPending,
                      onTap: chatAccess
                          ? () => controller.openChat(profile.id)
                          : () {
                              controller.requestChat(profile.id);
                              showPrototypeMessage(
                                context,
                                'Chat request sent',
                              );
                            },
                    ),
                    const SizedBox(width: 7),
                    _privacyAction(
                      icon: Icons.people_outline_rounded,
                      label: mateAccess
                          ? 'Mates'
                          : matePending
                          ? 'Mate sent'
                          : 'Mate request',
                      active: mateAccess || matePending,
                      onTap: () {
                        controller.requestMate(profile.id);
                        showPrototypeMessage(context, 'Mate request sent');
                      },
                    ),
                    const SizedBox(width: 7),
                    _privacyAction(
                      icon: Icons.blur_circular_rounded,
                      label: inOrbit ? 'In Orbit' : 'Orbit',
                      active: inOrbit,
                      onTap: () {
                        if (!mateAccess) {
                          showPrototypeMessage(
                            context,
                            'Mate access is required before adding to Orbit',
                          );
                          return;
                        }
                        controller.toggleOrbit(profile.id);
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _profilePhoto(
    Person profile,
    Color background,
    double size,
    bool reveal,
  ) => ColoredBox(
    color: background,
    child: Center(
      child: reveal
          ? PersonAvatar(person: profile, size: size, showLabel: false)
          : Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                PersonAvatar(person: profile, size: 86, showLabel: false),
                const SizedBox(height: 10),
                const Icon(
                  Icons.lock_outline_rounded,
                  size: 20,
                  semanticLabel: 'Profile photo locked',
                ),
              ],
            ),
    ),
  );

  Widget _privacyAction({
    required IconData icon,
    required String label,
    required bool active,
    required VoidCallback onTap,
  }) => Expanded(
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        height: 56,
        padding: const EdgeInsets.symmetric(horizontal: 5),
        decoration: BoxDecoration(
          color: active ? AppColors.softCobalt : AppColors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: active ? AppColors.cobalt : AppColors.line),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 18, color: AppColors.cobalt),
            const SizedBox(height: 3),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    ),
  );

  void _showSafetyActions(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.visibility_off_outlined),
                title: const Text('Hide this profile'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  AppProvider.read(context).go(AppScreen.explore);
                  showPrototypeMessage(context, 'Profile hidden from Explore');
                },
              ),
              ListTile(
                leading: const Icon(Icons.flag_outlined),
                title: const Text('Report profile'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  showPrototypeMessage(context, 'Report saved for review');
                },
              ),
              ListTile(
                leading: const Icon(Icons.shield_outlined),
                title: const Text('Safety centre'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  showPrototypeMessage(context, 'Safety centre opened');
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _meta(IconData icon, String text) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
    decoration: BoxDecoration(
      color: AppColors.ink.withValues(alpha: .72),
      borderRadius: BorderRadius.circular(99),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 12, color: AppColors.white),
        const SizedBox(width: 4),
        Text(
          text,
          style: const TextStyle(
            color: AppColors.white,
            fontSize: 10,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    ),
  );
}

class ConnectedScreen extends StatelessWidget {
  const ConnectedScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final controller = AppProvider.watch(context);
    final profile = personById(controller.state.profileId);
    return Scaffold(
      backgroundColor: AppColors.cobalt,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 48, 22, 24),
          child: Column(
            children: [
              const Text(
                "IT'S A TETCHE",
                style: TextStyle(
                  color: AppColors.yellow,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.2,
                  fontSize: 11,
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                "you're connected.",
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.white,
                  fontSize: 40,
                  height: .95,
                  letterSpacing: -1.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const Spacer(),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  PersonAvatar(tone: 2, size: 104),
                  Transform.translate(
                    offset: const Offset(-8, 20),
                    child: const CircleAvatar(
                      radius: 18,
                      backgroundColor: AppColors.yellow,
                      child: Icon(Icons.add_rounded, color: AppColors.ink),
                    ),
                  ),
                  Transform.translate(
                    offset: const Offset(-16, 0),
                    child: PersonAvatar(
                      person: profile,
                      size: 104,
                      showLabel: false,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 22,
                  vertical: 11,
                ),
                decoration: BoxDecoration(
                  color: AppColors.white,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  profile.initials,
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '${profile.age} · met ${profile.distance} away · just now',
                style: const TextStyle(color: Colors.white70, fontSize: 12),
              ),
              const Spacer(),
              Wrap(
                spacing: 7,
                children: [
                  ActionChip(
                    label: const Text('hey! coffee nearby?'),
                    onPressed: () => AppProvider.read(
                      context,
                    ).sendQuickReply('hey! coffee nearby?'),
                  ),
                  ActionChip(
                    label: const Text('what are you sketching?'),
                    onPressed: () => AppProvider.read(
                      context,
                    ).sendQuickReply('what are you sketching?'),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              PrimaryButton(
                label: 'Say hi to ${profile.initials}',
                yellow: true,
                onPressed: () => AppProvider.read(context).go(AppScreen.chat),
              ),
              const SizedBox(height: 9),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: OutlinedButton(
                  onPressed: () =>
                      AppProvider.read(context).go(AppScreen.explore),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.white,
                    side: const BorderSide(color: Colors.white54),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                  ),
                  child: const Text('Keep exploring ◆'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
