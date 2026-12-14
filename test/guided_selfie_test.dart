import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:tetche/models/guided_selfie.dart';

void main() {
  test('each move accepts only the intended yaw and pitch region', () {
    for (final target in SelfiePose.values) {
      for (final sample in SelfiePose.values) {
        expect(
          target.accepts(
            yaw: sample.yawDirection * 22.0,
            pitch: sample.pitchDirection * 17.0,
          ),
          target == sample,
        );
      }
    }
    expect(SelfiePose.left.accepts(yaw: -65, pitch: 0), isFalse);
    expect(SelfiePose.values, [
      SelfiePose.centre,
      SelfiePose.left,
      SelfiePose.right,
      SelfiePose.up,
      SelfiePose.down,
    ]);
    expect(
      SelfiePose.values.any((pose) => pose.accepts(yaw: -22, pitch: 17)),
      isFalse,
    );
  });

  test('a complete capture uses the straight-on frame for verification', () {
    final frames = {
      for (final pose in SelfiePose.values)
        pose: Uint8List.fromList([pose.index]),
    };
    expect(GuidedSelfie(frames).reference, same(frames[SelfiePose.centre]));

    frames.remove(SelfiePose.right);
    expect(() => GuidedSelfie(frames), throwsArgumentError);
  });
}
