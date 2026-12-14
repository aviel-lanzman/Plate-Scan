import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:plate_scan/services/plate_camera.dart';

import 'fake_camera_platform.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeCameraPlatform fake;
  late PlateCamera camera;

  setUp(() {
    fake = useFakeCamera();
    camera = PlateCamera();
    // Runs before the fake camera is removed (teardowns run last first).
    addTearDown(camera.dispose);
  });

  Future<void> start() => camera.start((_) {});

  /// Lets every already scheduled step of a pending call run.
  Future<void> settle() => Future<void>.delayed(Duration.zero);

  test('a camera that is off cannot zoom', () async {
    await camera.setZoom(3);

    expect(camera.canZoom, isFalse);
    expect(camera.zoom.value, 1);
    expect(fake.zoomCalls, isEmpty);
  });

  test('starting reads the range and leaves a camera at 1x alone', () async {
    await start();

    expect(camera.canZoom, isTrue);
    expect(camera.minZoom, 1);
    expect(camera.maxZoom, 8);
    expect(camera.zoom.value, 1);
    expect(fake.zoomCalls, isEmpty);
  });

  test('a range that starts above 1x moves the zoom into it', () async {
    fake.minZoom = 1.5;

    await start();

    expect(camera.zoom.value, 1.5);
    expect(fake.zoomCalls, [1.5]);
  });

  test('a maximum below the minimum means no zoom', () async {
    fake
      ..minZoom = 2
      ..maxZoom = 1;

    await start();

    expect(camera.maxZoom, 2);
    expect(camera.canZoom, isFalse);
  });

  test('the zoom is clamped to the range of the camera', () async {
    fake.minZoom = 0.5;
    await start();

    await camera.setZoom(20);
    expect(camera.zoom.value, 8);
    await camera.setZoom(0.1);
    expect(camera.zoom.value, 0.5);

    expect(fake.zoomCalls, [8.0, 0.5]);
  });

  test('calls made during a change collapse into the latest', () async {
    await start();
    final gate = fake.zoomGate = Completer<void>();

    final first = camera.setZoom(2);
    await camera.setZoom(3);
    await camera.setZoom(4);
    expect(camera.zoom.value, 4);
    expect(fake.zoomCalls, [2.0]);

    gate.complete();
    await first;
    expect(fake.zoomCalls, [2.0, 4.0]);

    await camera.setZoom(5);
    expect(fake.zoomCalls, [2.0, 4.0, 5.0]);
  });

  test('a failed change does not block the pending or later ones', () async {
    await start();
    final gate = fake.zoomGate = Completer<void>();
    fake.failZoom = true;

    final first = camera.setZoom(2);
    await camera.setZoom(3);
    fake.failZoom = false;
    gate.complete();
    await first;
    expect(fake.zoomCalls, [2.0, 3.0]);

    fake.failZoom = true;
    await camera.setZoom(4);
    fake.failZoom = false;
    await camera.setZoom(5);
    expect(fake.zoomCalls, [2.0, 3.0, 4.0, 5.0]);
  });

  test('stopping drops a change that was still waiting', () async {
    await start();
    final gate = fake.zoomGate = Completer<void>();

    final first = camera.setZoom(2);
    await camera.setZoom(3);
    await camera.stop();
    gate.complete();
    await first;

    expect(fake.zoomCalls, [2.0]);
  });

  test('the zoom is kept while stopped and re-applied on start', () async {
    fake.minZoom = 0.5;
    await start();
    await camera.setZoom(3);

    await camera.stop();
    expect(camera.zoom.value, 3);
    expect(camera.minZoom, 1);
    expect(camera.maxZoom, 1);
    expect(camera.canZoom, isFalse);
    await camera.setZoom(5);
    expect(camera.zoom.value, 3);

    await start();
    expect(camera.zoom.value, 3);
    expect(fake.zoomCalls, [3.0, 3.0]);
    expect(fake.zoomedCameras, [1, 2]);
  });

  test('a kept zoom is clamped to the range found on restart', () async {
    await start();
    await camera.setZoom(6);
    await camera.stop();
    fake.maxZoom = 4;

    await start();

    expect(camera.zoom.value, 4);
    expect(fake.zoomCalls, [6.0, 4.0]);
  });

  for (final (name, breakCamera) in <(String, void Function())>[
    ('the range cannot be read', () => fake.failZoomRange = true),
    ('the kept zoom cannot be re-applied', () => fake.failZoom = true),
  ]) {
    test('when $name the camera still runs, without zoom', () async {
      await start();
      await camera.setZoom(3);
      await camera.stop();
      breakCamera();

      await start();

      expect(camera.isRunning, isTrue);
      expect(camera.canZoom, isFalse);
      expect(camera.minZoom, 1);
      expect(camera.maxZoom, 1);
      expect(camera.zoom.value, 1);
    });
  }

  test('a failed zoom read leaves no range behind', () async {
    fake
      ..minZoom = 1.5
      ..failZoom = true;

    await start();

    expect(camera.minZoom, 1);
    expect(camera.maxZoom, 1);
    expect(camera.zoom.value, 1);
  });

  test('a camera that failed to start cannot zoom', () async {
    fake.failStream = true;

    await expectLater(start(), throwsException);
    await settle();

    expect(camera.canZoom, isFalse);
    await camera.setZoom(3);
    expect(fake.zoomCalls, isEmpty);
  });
}
