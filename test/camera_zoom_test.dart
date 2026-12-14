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

    test('a top exactly one step above a preset gets a button', () {
      expect(CameraZoomLayer.buttonsFor(1, 3), [1.0, 2.0, 3.0]);
    });

    test('a preset at either end of the range is offered', () {
      expect(CameraZoomLayer.buttonsFor(2, 5), [2.0, 5.0]);
    });

    test('presets below the range are left out', () {
      expect(CameraZoomLayer.buttonsFor(1.5, 10), [2.0, 5.0]);
    });

    test('a range without a preset offers its top', () {
      expect(CameraZoomLayer.buttonsFor(6, 10), [10.0]);
      expect(CameraZoomLayer.buttonsFor(2.5, 4), [4.0]);
    });
  });

  test('zoom labels', () {
    expect(zoomLabel(1), '1×');
    expect(zoomLabel(2.0), '2×');
    expect(zoomLabel(2.34), '2.3×');
    expect(zoomLabel(2.5, sign: false), '2.5');
    expect(zoomLabel(2.36), '2.4×');
    expect(zoomLabel(1.96), '2×');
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
      isSemantics(isButton: true, isSelected: true, hasTapAction: true),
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

  testWidgets('the higher ratios are on top, and only one is selected', (
    tester,
  ) async {
    final zoom = ValueNotifier<double>(2.01);
    addTearDown(zoom.dispose);
    await pumpLayer(tester, zoom: zoom);

    expect(
      tester.getCenter(find.text('5×')).dy,
      lessThan(tester.getCenter(find.text('1×')).dy),
    );
    // Close enough to a preset counts as on it.
    expect(find.text('2.0×'), findsNothing);
    expect(find.text('2×'), findsOneWidget);
    for (final (ratio, selected) in [(1, false), (2, true), (5, false)]) {
      expect(
        tester.getSemantics(find.bySemanticsLabel('זום פי $ratio')),
        isSemantics(isSelected: selected),
        reason: '$ratio×',
      );
    }

    zoom.value = 2.1;
    await tester.pump();
    expect(find.text('2.1×'), findsOneWidget);
    expect(find.bySemanticsLabel('זום פי 2.1'), findsOneWidget);
    expect(
      tester.getSemantics(find.bySemanticsLabel('זום פי 2')),
      isSemantics(isSelected: false),
    );
  });

  testWidgets('a pinch scales the zoom it started from', (tester) async {
    final zoom = ValueNotifier<double>(4);
    addTearDown(zoom.dispose);
    final calls = await pumpLayer(tester, zoom: zoom, max: 100);

    final center = tester.getCenter(find.byType(CameraZoomLayer));
    final a = await tester.startGesture(center - const Offset(100, 0));
    final b = await tester.startGesture(center + const Offset(100, 0));
    Future<double> spread(double half) async {
      await a.moveTo(center - Offset(half, 0));
      await b.moveTo(center + Offset(half, 0));
      await tester.pump();
      return calls.last;
    }

    await spread(160);
    final at200 = await spread(200);
    final at250 = await spread(250);
    await a.up();
    await b.up();

    // Following the fingers, not compounding every update.
    expect(at250 / at200, closeTo(1.25, 0.001));
    // Based on the zoom of 4 the pinch started at, not on 1.
    expect(at200, greaterThan(4));
  });

  testWidgets('one finger does not zoom', (tester) async {
    final zoom = ValueNotifier<double>(2);
    addTearDown(zoom.dispose);
    final calls = await pumpLayer(tester, zoom: zoom);

    await tester.dragFrom(const Offset(200, 300), const Offset(150, 0));
    await tester.pump();

    expect(calls, isEmpty);
  });

  testWidgets('taps outside the buttons reach the widgets under it', (
    tester,
  ) async {
    final zoom = ValueNotifier<double>(1);
    addTearDown(zoom.dispose);
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Stack(
            fit: StackFit.expand,
            children: [
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => taps++,
              ),
              CameraZoomLayer(
                zoom: zoom,
                minZoom: 1,
                maxZoom: 8,
                onZoom: (_) {},
              ),
            ],
          ),
        ),
      ),
    );

    await tester.tapAt(const Offset(100, 300));

    expect(taps, 1);
  });
}
