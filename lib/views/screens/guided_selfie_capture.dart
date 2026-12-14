import 'dart:async';
import 'dart:math' as math;

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:tetche/core/app_theme.dart';
import 'package:tetche/models/guided_selfie.dart';
import 'package:tetche/services/selfie_camera_frame.dart';
import 'package:tetche/views/widgets/tetche_widgets.dart';

extension SelfiePoseIcon on SelfiePose {
  IconData get icon => switch (this) {
    SelfiePose.centre => Icons.center_focus_strong_outlined,
    SelfiePose.left => Icons.arrow_back_rounded,
    SelfiePose.right => Icons.arrow_forward_rounded,
    SelfiePose.up => Icons.arrow_upward_rounded,
    SelfiePose.down => Icons.arrow_downward_rounded,
  };
}

class GuidedSelfieCapture extends StatefulWidget {
  const GuidedSelfieCapture({super.key});

  @override
  State<GuidedSelfieCapture> createState() => _GuidedSelfieCaptureState();
}

class _GuidedSelfieCaptureState extends State<GuidedSelfieCapture>
    with WidgetsBindingObserver {
  static const _ovalSize = Size(218, 278);
  static const _holdMillis = 400;

  final _detector = FaceDetector(options: FaceDetectorOptions());
  final _poses = <SelfiePose, Uint8List>{};
  final _clock = Stopwatch()..start();
  CameraController? _camera;
  Future<void> _cameraWork = Future<void>.value();
  Future<void>? _frameWork;
  bool _foreground = true;
  bool _finished = false;
  String? _error;
  String _hint = 'Keep your face inside the oval.';
  int? _holdStartedAt;
  double _holdProgress = 0;
  int _nextSampleAt = 0;

  bool get _android => defaultTargetPlatform == TargetPlatform.android;
  bool get _needsCamera =>
      mounted && _foreground && !_finished && _error == null;
  SelfiePose get _target => SelfiePose.values[_poses.length];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scheduleCamera();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _waitFor('Keep your face inside the oval.');
    _scheduleCamera();
  }

  void _scheduleCamera() {
    _cameraWork = _cameraWork.then((_) => _syncCamera());
  }

  Future<void> _syncCamera() async {
    if (!_needsCamera) {
      final camera = _camera;
      if (camera != null) {
        if (mounted) {
          setState(() => _camera = null);
        } else {
          _camera = null;
        }
        await _disposeCamera(camera);
      }
      return;
    }
    if (_camera != null) return;
    if (kIsWeb || (!_android && defaultTargetPlatform != TargetPlatform.iOS)) {
      _fail('Guided selfies are available on Android and iPhone.');
      return;
    }

    CameraController? opening;
    try {
      final cameras = await availableCameras();
      if (!_needsCamera) return;
      final front = cameras
          .where((camera) => camera.lensDirection == CameraLensDirection.front)
          .firstOrNull;
      if (front == null) {
        _fail(
          'A front camera is needed. Open Tetche on a phone with a front camera.',
        );
        return;
      }
      final camera = CameraController(
        front,
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: _android
            ? ImageFormatGroup.nv21
            : ImageFormatGroup.bgra8888,
      );
      opening = camera;
      await camera.initialize();
      if (!_needsCamera) {
        await _disposeCamera(camera);
        return;
      }
      await camera.lockCaptureOrientation(DeviceOrientation.portraitUp);
      if (!_needsCamera) {
        await _disposeCamera(camera);
        return;
      }
      setState(() => _camera = camera);
      await camera.startImageStream((image) => _onFrame(camera, image));
    } on CameraException catch (error) {
      if (opening != null && !identical(opening, _camera)) {
        await _disposeCamera(opening);
      }
      _fail(switch (error.code) {
        'CameraAccessDenied' ||
        'CameraAccessDeniedWithoutPrompt' ||
        'CameraAccessRestricted' =>
          'Allow camera access in Settings, then try again.',
        _ => 'The front camera could not start. Try again.',
      });
    } on Exception {
      if (opening != null && !identical(opening, _camera)) {
        await _disposeCamera(opening);
      }
      _fail('The front camera could not start. Try again.');
    }
  }

  Future<void> _disposeCamera(CameraController camera) async {
    try {
      await camera.dispose();
    } on Exception {
      // The platform may have already released the camera.
    }
  }

  void _fail(String message) {
    if (!mounted || _finished) return;
    setState(() => _error = message);
    _scheduleCamera();
  }

  void _onFrame(CameraController camera, CameraImage image) {
    if (!_needsCamera || !identical(camera, _camera) || _frameWork != null) {
      return;
    }
    if (_clock.elapsedMilliseconds < _nextSampleAt) return;
    _nextSampleAt = _clock.elapsedMilliseconds + 125;
    _frameWork = _analyse(camera, image).whenComplete(() => _frameWork = null);
  }

  Future<void> _analyse(CameraController camera, CameraImage image) async {
    try {
      if (camera.value.deviceOrientation != DeviceOrientation.portraitUp) {
        _waitFor('Hold your phone upright.');
        return;
      }
      final frame = SelfieCameraFrame.fromCamera(
        image,
        camera: camera.description,
        android: _android,
      );
      if (frame == null) {
        _fail('This camera could not provide a compatible preview.');
        return;
      }
      final faces = await _detector.processImage(frame.input);
      if (!_needsCamera || !identical(camera, _camera)) return;
      if (faces.length != 1) {
        _waitFor(
          faces.isEmpty
              ? 'Keep your face inside the oval.'
              : 'Only one face at a time.',
        );
        return;
      }
      final face = faces.single;
      final size = frame.uprightSize;
      final visible = Alignment.center.inscribe(
        applyBoxFit(BoxFit.cover, size, _ovalSize).source,
        Offset.zero & size,
      );
      final bounds = face.boundingBox;
      if (bounds.width < visible.width * .40) {
        _waitFor('Move a little closer.');
        return;
      }
      if (!_insideFaceOval(bounds, visible)) {
        _waitFor('Centre your whole face inside the oval.');
        return;
      }
      final yaw = face.headEulerAngleY;
      final pitch = face.headEulerAngleX;
      final roll = face.headEulerAngleZ;
      // Android analyses unmirrored frames. The front-facing iOS stream
      // is mirrored by AVFoundation.
      if (yaw == null ||
          pitch == null ||
          (roll != null && roll.abs() > 20) ||
          !_target.accepts(yaw: _android ? -yaw : yaw, pitch: pitch)) {
        _waitFor('Move slowly and keep your face in the oval.');
        return;
      }
      final now = _clock.elapsedMilliseconds;
      _holdStartedAt ??= now;
      final elapsed = now - _holdStartedAt!;
      _setHint(
        'Hold still…',
        progress: (elapsed / _holdMillis).clamp(0.0, 1.0),
      );
      if (elapsed < _holdMillis) return;

      final pose = _target;
      final png = await frame.toPng();
      if (!mounted ||
          !_needsCamera ||
          !identical(camera, _camera) ||
          ModalRoute.of(context)?.isCurrent != true) {
        return;
      }
      _holdStartedAt = null;
      _holdProgress = 0;
      _poses[pose] = png;
      if (_poses.length == SelfiePose.values.length) {
        _finished = true;
        _scheduleCamera();
        Navigator.of(context).pop(GuidedSelfie(_poses));
      } else {
        setState(() => _hint = 'Move slowly and keep your face in the oval.');
      }
    } catch (_) {
      if (_needsCamera && identical(camera, _camera)) {
        _fail('Could not analyse this camera frame. Try again.');
      }
    }
  }

  void _waitFor(String hint) {
    _holdStartedAt = null;
    _setHint(hint);
  }

  void _setHint(String hint, {double progress = 0}) {
    if (_hint == hint && _holdProgress == progress) return;
    setState(() {
      _hint = hint;
      _holdProgress = progress;
    });
  }

  static bool _insideFaceOval(Rect face, Rect preview) {
    for (final edge in [
      face.topCenter,
      face.bottomCenter,
      face.centerLeft,
      face.centerRight,
    ]) {
      final offset = edge - preview.center;
      final x = offset.dx / (preview.width / 2);
      final y = offset.dy / (preview.height / 2);
      if (x * x + y * y > .96) return false;
    }
    return true;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _finished = true;
    _scheduleCamera();
    unawaited(_closeDetector());
    super.dispose();
  }

  Future<void> _closeDetector() async {
    await _frameWork;
    try {
      await _detector.close();
    } on Exception {
      // The detector may not have been initialized.
    }
  }

  @override
  Widget build(BuildContext context) {
    final camera = _camera;
    final previewSize = camera?.value.previewSize;
    final total = SelfiePose.values.length;
    final completed = _poses.length;
    final progress = (_poses.length + _holdProgress) / total;
    final motion = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 180);
    final error = _error;
    return Scaffold(
      backgroundColor: AppColors.white,
      appBar: AppBar(
        backgroundColor: AppColors.white,
        title: const Text('Quick selfie'),
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = math
                .min(
                  constraints.maxWidth - 48,
                  (constraints.maxHeight * .40).clamp(156.0, 258.0),
                )
                .toDouble();
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 14, 24, 24),
              child: Column(
                children: [
                  Semantics(
                    label: '$completed of $total poses captured',
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        for (final (index, pose) in SelfiePose.values.indexed)
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: AnimatedContainer(
                              duration: motion,
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: index == completed
                                    ? AppColors.cobalt
                                    : AppColors.softCobalt,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(
                                index < completed
                                    ? Icons.check_rounded
                                    : pose.icon,
                                size: 18,
                                color: index == completed
                                    ? AppColors.white
                                    : AppColors.cobalt,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  AnimatedSwitcher(
                    duration: motion,
                    child: Text(
                      error != null
                          ? 'Camera unavailable'
                          : _finished
                          ? 'Capture complete'
                          : _target.prompt,
                      key: ValueKey((error != null, completed)),
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: width,
                    child: AspectRatio(
                      aspectRatio: _ovalSize.aspectRatio,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          ClipOval(
                            child: ColoredBox(
                              color: AppColors.softCobalt,
                              child:
                                  camera != null &&
                                      previewSize != null &&
                                      error == null
                                  ? FittedBox(
                                      fit: BoxFit.cover,
                                      child: SizedBox(
                                        width: previewSize.height,
                                        height: previewSize.width,
                                        child: CameraPreview(camera),
                                      ),
                                    )
                                  : Center(
                                      child: error == null && !_finished
                                          ? const CircularProgressIndicator()
                                          : Icon(
                                              _finished
                                                  ? Icons.check_rounded
                                                  : Icons
                                                        .no_photography_outlined,
                                              size: 40,
                                              color: AppColors.cobalt,
                                            ),
                                    ),
                            ),
                          ),
                          IgnorePointer(
                            child: TweenAnimationBuilder<double>(
                              tween: Tween(end: progress),
                              duration: motion,
                              curve: Curves.easeOutCubic,
                              builder: (_, value, _) => CustomPaint(
                                painter: _FaceOvalProgress(value),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      error ??
                          (_finished
                              ? 'All poses captured.'
                              : camera == null
                              ? 'Opening the front camera…'
                              : _hint),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: AppColors.ink,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (error != null) ...[
                    const SizedBox(height: 20),
                    PrimaryButton(
                      label: 'Try again',
                      onPressed: () {
                        setState(() => _error = null);
                        _scheduleCamera();
                      },
                    ),
                  ],
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _FaceOvalProgress extends CustomPainter {
  const _FaceOvalProgress(this.progress);

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final oval = (Offset.zero & size).deflate(3);
    const gap = .045;
    final segment = 2 * math.pi / SelfiePose.values.length;
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..color = AppColors.cobalt.withValues(alpha: .20);
    final fill = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..color = AppColors.cobalt;
    for (var index = 0; index < SelfiePose.values.length; index++) {
      final start = -math.pi / 2 + index * segment + gap;
      final length = segment - gap * 2;
      canvas.drawArc(oval, start, length, false, track);
      final completed = (progress * SelfiePose.values.length - index).clamp(
        0.0,
        1.0,
      );
      if (completed > 0) {
        canvas.drawArc(oval, start, length * completed, false, fill);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _FaceOvalProgress oldDelegate) =>
      oldDelegate.progress != progress;
}
