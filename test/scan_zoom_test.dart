import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plate_scan/app_services.dart';
import 'package:plate_scan/screens/continuous_scan_screen.dart';
import 'package:plate_scan/screens/single_scan_screen.dart';

import 'fake_camera_platform.dart';

void main() {
  final screens = <String, Widget Function()>{
    'point and shoot': () => SingleScanScreen(services: AppServices()),
    'continuous scan': () => ContinuousScanScreen(services: AppServices()),
  };

  /// The wakelock plugin of the continuous screen, answering "done".
  void fakeWakelock(WidgetTester tester) {
    const channel =
        'dev.flutter.pigeon.wakelock_plus_platform_interface.'
        'WakelockPlusApi.toggle';
    tester.binding.defaultBinaryMessenger.setMockMessageHandler(
      channel,
      (_) async => const StandardMessageCodec().encodeMessage(<Object?>[null]),
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMessageHandler(
        channel,
        null,
      ),
    );
  }

  /// Closing the screen disposes the camera while the fake is still there.
  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  }

  for (final MapEntry(key: name, value: build) in screens.entries) {
    testWidgets('$name: the zoom buttons zoom the camera', (tester) async {
      final fake = useFakeCamera();
      fakeWakelock(tester);
      await tester.pumpWidget(MaterialApp(home: build()));
      await tester.pumpAndSettle();

      await tester.tap(find.text('2×'));
      await tester.pump();

      expect(fake.zoomCalls, [2.0]);
      expect(
        tester.getSemantics(find.bySemanticsLabel('זום פי 2')),
        isSemantics(isSelected: true),
      );
      await close(tester);
    });
  }

  testWidgets('the buttons start at the minimum of the camera', (tester) async {
    useFakeCamera().minZoom = 1.5;
    await tester.pumpWidget(MaterialApp(home: screens['point and shoot']!()));
    await tester.pumpAndSettle();

    expect(find.text('1×'), findsNothing);
    expect(find.text('2×'), findsOneWidget);
    await close(tester);
  });

  testWidgets('a camera that cannot zoom shows no buttons', (tester) async {
    useFakeCamera().maxZoom = 1;
    await tester.pumpWidget(MaterialApp(home: screens['point and shoot']!()));
    await tester.pumpAndSettle();

    expect(find.text('1×'), findsNothing);
    await close(tester);
  });

  testWidgets('no buttons while a failed camera is being retried', (
    tester,
  ) async {
    // The first start reads a zoom range and then fails.
    final fake = useFakeCamera()..failStream = true;
    await tester.pumpWidget(MaterialApp(home: screens['point and shoot']!()));
    await tester.pumpAndSettle();
    final gate = fake.initGate = Completer<void>();
    fake.failStream = false;

    await tester.tap(find.text('נסה שוב'));
    await tester.pump();
    expect(find.text('1×'), findsNothing);

    gate.complete();
    await tester.pumpAndSettle();
    expect(find.text('1×'), findsOneWidget);
    await close(tester);
  });
}
