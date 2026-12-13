import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plate_scan/widgets/camera_zoom.dart';

void main() {
  group('zoom buttons for a camera range', () {
    test('a camera that cannot zoom gets no buttons', () {
      expect(CameraZoomLayer.buttonsFor(1, 1), isEmpty);
    });

    test('presets inside the range', () {
      expect(CameraZoomLayer.buttonsFor(1, 10), [1.0, 2.0, 5.0]);
      expect(CameraZoomLayer.buttonsFor(0.5, 8), [1.0, 2.0, 5.0]);
    });

    test('the top of a short range gets a button', () {
      expect(CameraZoomLayer.buttonsFor(1, 4), [1.0, 2.0, 4.0]);
      expect(CameraZoomLayer.buttonsFor(1, 3.47), [1.0, 2.0, 3.4]);
    });

    test('no extra button just above a preset', () {
      expect(CameraZoomLayer.buttonsFor(1, 2.5), [1.0, 2.0]);
    });
  });

  test('zoom labels', () {
    expect(zoomLabel(1), '1×');
    expect(zoomLabel(2.0), '2×');
    expect(zoomLabel(2.34), '2.3×');
    expect(zoomLabel(2.5, sign: false), '2.5');
  });

  Future<List<double>> pumpLayer(
    WidgetTester tester, {
    required ValueNotifier<double> zoom,
    double min = 1,
    double max = 8,
  }) async {
    final calls = <double>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CameraZoomLayer(
            zoom: zoom,
            minZoom: min,
            maxZoom: max,
            onZoom: (level) {
              calls.add(level);
              zoom.value = level;
            },
          ),
        ),
      ),
    );
    return calls;
  }

  testWidgets('nothing is shown when the camera cannot zoom', (tester) async {
    final zoom = ValueNotifier<double>(1);
    addTearDown(zoom.dispose);
    await pumpLayer(tester, zoom: zoom, max: 1);
    expect(find.text('1×'), findsNothing);
    expect(find.byType(InkResponse), findsNothing);
  });

  testWidgets('tapping a button zooms to it', (tester) async {
    final zoom = ValueNotifier<double>(1);
    addTearDown(zoom.dispose);
    final calls = await pumpLayer(tester, zoom: zoom);
    expect(find.text('1×'), findsOneWidget);
    expect(find.text('2×'), findsOneWidget);
    expect(find.text('5×'), findsOneWidget);

    await tester.tap(find.text('2×'));
    await tester.pump();
    expect(calls, [2.0]);
    expect(
      tester.getSemantics(find.bySemanticsLabel('זום פי 2')),
      containsSemantics(isButton: true, isSelected: true, hasTapAction: true),
    );
  });

  testWidgets('a level between presets is shown next to the buttons', (
    tester,
  ) async {
    final zoom = ValueNotifier<double>(3.2);
    addTearDown(zoom.dispose);
    await pumpLayer(tester, zoom: zoom);
    expect(find.text('3.2×'), findsOneWidget);

    zoom.value = 5;
    await tester.pump();
    expect(find.text('3.2×'), findsNothing);
  });

  testWidgets('pinching out zooms in', (tester) async {
    final zoom = ValueNotifier<double>(1);
    addTearDown(zoom.dispose);
    final calls = await pumpLayer(tester, zoom: zoom);

    final center = tester.getCenter(find.byType(CameraZoomLayer));
    final a = await tester.startGesture(center - const Offset(40, 0));
    final b = await tester.startGesture(center + const Offset(40, 0));
    await tester.pump();
    for (var i = 0; i < 5; i++) {
      await a.moveBy(const Offset(-20, 0));
      await b.moveBy(const Offset(20, 0));
      await tester.pump();
    }
    await a.up();
    await b.up();

    expect(calls, isNotEmpty);
    expect(calls.last, greaterThan(1.0));
  });
}
