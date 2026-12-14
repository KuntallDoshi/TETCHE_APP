import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:camera/camera.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

// Flutter's camera backends supply packed NV21 on Android and rotated BGRA
// on iOS. Keep the original frame so the reviewed image is the detected one.
class SelfieCameraFrame {
  const SelfieCameraFrame._(
    this.image,
    this.input,
    this.rotation,
    this.android,
  );

  final CameraImage image;
  final InputImage input;
  final int rotation;
  final bool android;

  static SelfieCameraFrame? fromCamera(
    CameraImage image, {
    required CameraDescription camera,
    required bool android,
  }) {
    final rotation = android ? camera.sensorOrientation : 0;
    final inputRotation = InputImageRotationValue.fromRawValue(rotation);
    final format = android ? InputImageFormat.nv21 : InputImageFormat.bgra8888;
    if (inputRotation == null ||
        image.planes.length != 1 ||
        InputImageFormatValue.fromRawValue(image.format.raw) != format) {
      return null;
    }
    final plane = image.planes.single;
    return SelfieCameraFrame._(
      image,
      InputImage.fromBytes(
        bytes: plane.bytes,
        metadata: InputImageMetadata(
          size: ui.Size(image.width.toDouble(), image.height.toDouble()),
          rotation: inputRotation,
          format: format,
          bytesPerRow: plane.bytesPerRow,
        ),
      ),
      rotation,
      android,
    );
  }

  ui.Size get uprightSize {
    final size = ui.Size(image.width.toDouble(), image.height.toDouble());
    return rotation % 180 == 0 ? size : size.flipped;
  }

  Future<Uint8List> toPng() async {
    final plane = image.planes.single;
    final pixels = android ? _nv21ToRgba(plane.bytes) : plane.bytes;
    final buffer = await ui.ImmutableBuffer.fromUint8List(pixels);
    try {
      final descriptor = ui.ImageDescriptor.raw(
        buffer,
        width: image.width,
        height: image.height,
        rowBytes: android ? image.width * 4 : plane.bytesPerRow,
        pixelFormat: android
            ? ui.PixelFormat.rgba8888
            : ui.PixelFormat.bgra8888,
      );
      try {
        final codec = await descriptor.instantiateCodec();
        try {
          final frame = await codec.getNextFrame();
          try {
            return await _encode(frame.image);
          } finally {
            frame.image.dispose();
          }
        } finally {
          codec.dispose();
        }
      } finally {
        descriptor.dispose();
      }
    } finally {
      buffer.dispose();
    }
  }

  Future<Uint8List> _encode(ui.Image decoded) async {
    final size = uprightSize;
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder)
      ..translate(size.width / 2, size.height / 2)
      ..rotate(rotation * math.pi / 180)
      ..drawImage(
        decoded,
        ui.Offset(-decoded.width / 2, -decoded.height / 2),
        ui.Paint(),
      );
    final picture = recorder.endRecording();
    try {
      final upright = await picture.toImage(
        size.width.toInt(),
        size.height.toInt(),
      );
      try {
        final png = await upright.toByteData(format: ui.ImageByteFormat.png);
        if (png == null) {
          throw StateError('The camera frame could not be encoded.');
        }
        return png.buffer.asUint8List(png.offsetInBytes, png.lengthInBytes);
      } finally {
        upright.dispose();
      }
    } finally {
      picture.dispose();
    }
  }

  Uint8List _nv21ToRgba(Uint8List nv21) {
    final width = image.width;
    final height = image.height;
    final yLength = width * height;
    final rgba = Uint8List(yLength * 4);
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        final valueIndex = y * width + x;
        final chroma = yLength + (y ~/ 2) * width + (x & ~1);
        final luma = math.max(0, nv21[valueIndex] - 16) * 298;
        final v = nv21[chroma] - 128;
        final u = nv21[chroma + 1] - 128;
        final offset = valueIndex * 4;
        rgba[offset] = ((luma + 409 * v + 128) >> 8).clamp(0, 255);
        rgba[offset + 1] = ((luma - 100 * u - 208 * v + 128) >> 8).clamp(
          0,
          255,
        );
        rgba[offset + 2] = ((luma + 516 * u + 128) >> 8).clamp(0, 255);
        rgba[offset + 3] = 255;
      }
    }
    return rgba;
  }
}
