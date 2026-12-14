import 'dart:async';

import 'package:camera_platform_interface/camera_platform_interface.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// A back camera that exists only in memory, with a scriptable zoom.
class FakeCameraPlatform extends CameraPlatform {
  double minZoom = 1;
  double maxZoom = 8;
  bool failZoomRange = false;
  bool failZoom = false;
  bool failStream = false;

  /// While set, initializing a camera waits for it.
  Completer<void>? initGate;

  /// While set, setZoomLevel waits for it.
  Completer<void>? zoomGate;

  /// Every zoom level sent to a camera, and the camera it was sent to.
  final zoomCalls = <double>[];
  final zoomedCameras = <int>[];
  int camerasCreated = 0;

  @override
  Future<List<CameraDescription>> availableCameras() async => const [
    CameraDescription(
      name: 'back',
      lensDirection: CameraLensDirection.back,
      sensorOrientation: 90,
    ),
  ];

  @override
  Future<int> createCameraWithSettings(
    CameraDescription cameraDescription,
    MediaSettings mediaSettings,
  ) async => ++camerasCreated;

  @override
  Future<void> initializeCamera(
    int cameraId, {
    ImageFormatGroup imageFormatGroup = ImageFormatGroup.unknown,
  }) async => initGate?.future;

  @override
  Stream<CameraInitializedEvent> onCameraInitialized(int cameraId) =>
      Stream.value(
        CameraInitializedEvent(
          cameraId,
          1280,
          720,
          ExposureMode.auto,
          false,
          FocusMode.auto,
          false,
        ),
      );

  @override
  Stream<CameraErrorEvent> onCameraError(int cameraId) =>
      StreamController<CameraErrorEvent>().stream;

  @override
  Stream<DeviceOrientationChangedEvent> onDeviceOrientationChanged() =>
      const Stream.empty();

  @override
  bool supportsImageStreaming() => true;

  @override
  Stream<CameraImageData> onStreamedFrameAvailable(
    int cameraId, {
    CameraImageStreamOptions? options,
  }) {
    if (failStream) throw PlatformException(code: 'stream');
    return const Stream.empty();
  }

  @override
  Future<double> getMinZoomLevel(int cameraId) async => minZoom;

  @override
  Future<double> getMaxZoomLevel(int cameraId) async {
    if (failZoomRange) throw PlatformException(code: 'range');
    return maxZoom;
  }

  @override
  Future<void> setZoomLevel(int cameraId, double zoom) async {
    zoomCalls.add(zoom);
    zoomedCameras.add(cameraId);
    final fail = failZoom;
    await zoomGate?.future;
    if (fail) throw PlatformException(code: 'zoom');
  }

  @override
  Widget buildPreview(int cameraId) => const SizedBox.expand();

  @override
  Future<void> dispose(int cameraId) async {}
}

/// Installs a fake camera, and answers the plugin channel the text recognizer
/// is closed through. Call it from inside a test.
FakeCameraPlatform useFakeCamera() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  const recognizer = MethodChannel('google_mlkit_text_recognizer');
  binding.defaultBinaryMessenger.setMockMethodCallHandler(
    recognizer,
    (_) async => null,
  );
  final previous = CameraPlatform.instance;
  final fake = FakeCameraPlatform();
  CameraPlatform.instance = fake;
  addTearDown(() {
    CameraPlatform.instance = previous;
    binding.defaultBinaryMessenger.setMockMethodCallHandler(recognizer, null);
  });
  return fake;
}
