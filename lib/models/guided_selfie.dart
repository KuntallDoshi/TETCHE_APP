import 'dart:typed_data';

enum SelfiePose {
  centre('Look straight ahead', 0, 0),
  left('Turn left', -1, 0),
  right('Turn right', 1, 0),
  up('Look up', 0, 1),
  down('Look down', 0, -1);

  const SelfiePose(this.prompt, this.yawDirection, this.pitchDirection);

  final String prompt;
  final int yawDirection;
  final int pitchDirection;

  bool accepts({required double yaw, required double pitch}) =>
      _matches(yaw, yawDirection, 17, 35) &&
      _matches(pitch, pitchDirection, 13, 32);

  static bool _matches(double angle, int direction, double min, double max) {
    if (direction == 0) return angle.abs() < 11;
    final directed = angle * direction;
    return directed >= min && directed <= max;
  }
}

class GuidedSelfie {
  GuidedSelfie(Map<SelfiePose, Uint8List> poses)
    : poses = Map.unmodifiable(poses) {
    if (SelfiePose.values.any((pose) => this.poses[pose]?.isNotEmpty != true)) {
      throw ArgumentError('All five selfie poses are required.');
    }
  }

  final Map<SelfiePose, Uint8List> poses;

  Uint8List get reference => poses[SelfiePose.centre]!;
}
