import 'dart:async';

import 'package:blujem/ui/feedback.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sensors_plus/sensors_plus.dart';

void main() {
  test('the reshuffle comes after the shake stops, once per shake', () async {
    final readings = StreamController<AccelerometerEvent>();
    var now = DateTime(2026, 10, 29, 10);
    var shakes = 0;
    final detector = ShakeDetector(() => shakes++, events: readings.stream, clock: () => now)..start();

    AccelerometerEvent g(double force) => AccelerometerEvent(0, 0, force * 9.80665, now);
    Future<void> reading(double force, {int afterMs = 0}) async {
      now = now.add(Duration(milliseconds: afterMs));
      readings.add(g(force));
      await Future<void>.delayed(Duration.zero);
    }

    await reading(1); // resting: nothing
    expect(shakes, 0);
    // One hard shake: several readings over 2.4 g within half a second.
    for (var i = 0; i < 8; i++) {
      await reading(3.2, afterMs: 60);
    }
    expect(shakes, 0, reason: 'still shaking: nothing moves yet');
    await reading(1.9, afterMs: 100); // slowing, not yet at rest
    expect(shakes, 0);
    await reading(1, afterMs: 100); // at rest, but only just
    expect(shakes, 0, reason: 'the phone must stay still a moment first');
    await reading(1, afterMs: 400);
    expect(shakes, 1, reason: 'the phone is still: now the letters mix');
    await reading(1, afterMs: 100);
    expect(shakes, 1, reason: 'one shake, one reshuffle');

    await reading(3.5, afterMs: 300); // inside the 1.2 s cooldown: ignored
    await reading(1, afterMs: 600);
    expect(shakes, 1);
    await reading(3.5, afterMs: 1000); // a fresh shake, well after
    expect(shakes, 1, reason: 'not until it stops');
    await reading(1, afterMs: 500);
    expect(shakes, 2);

    detector.stop();
    await readings.close();
  });

  test('a long shake waits for its end, however long it goes on', () async {
    final readings = StreamController<AccelerometerEvent>();
    var now = DateTime(2026, 10, 29, 10);
    var shakes = 0;
    final detector = ShakeDetector(() => shakes++, events: readings.stream, clock: () => now)..start();
    Future<void> reading(double force, int afterMs) async {
      now = now.add(Duration(milliseconds: afterMs));
      readings.add(AccelerometerEvent(0, 0, force * 9.80665, now));
      await Future<void>.delayed(Duration.zero);
    }

    for (var i = 0; i < 100; i++) {
      await reading(3, 60); // six seconds of shaking
    }
    expect(shakes, 0);
    await reading(1, 500);
    expect(shakes, 1);

    detector.stop();
    await readings.close();
  });
}
