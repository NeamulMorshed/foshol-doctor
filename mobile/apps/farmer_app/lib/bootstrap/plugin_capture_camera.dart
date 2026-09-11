import 'package:camera/camera.dart';
import 'package:fd_farmer_ui/fd_farmer_ui.dart';
import 'package:flutter/widgets.dart';

// Guided capture's camera: the back camera at 720p. Each YUV frame's luma plane goes to
// the coach, as spike S1 measured it.
final class PluginCaptureCamera implements CaptureCamera {
  CameraController? _controller;

  @override
  Future<CameraStart> start(void Function(LumaFrame frame) onFrame) async {
    final List<CameraDescription> cameras;
    try {
      cameras = await availableCameras();
    } on CameraException {
      return CameraStart.unavailable;
    }
    if (cameras.isEmpty) return CameraStart.unavailable;
    final back = cameras.firstWhere(
      (c) => c.lensDirection == CameraLensDirection.back,
      orElse: () => cameras.first,
    );
    final controller = CameraController(
      back,
      ResolutionPreset.high,
      enableAudio: false,
      imageFormatGroup: ImageFormatGroup.yuv420,
    );
    try {
      await controller.initialize();
    } on CameraException catch (error) {
      await controller.dispose();
      return error.code.startsWith('CameraAccess')
          ? CameraStart.denied
          : CameraStart.unavailable;
    }
    _controller = controller;
    await controller.startImageStream((image) {
      final luma = image.planes.first;
      onFrame(
        LumaFrame(
          bytes: luma.bytes,
          width: image.width,
          height: image.height,
          rowStride: luma.bytesPerRow,
        ),
      );
    });
    return CameraStart.started;
  }

  @override
  Widget preview() {
    final controller = _controller;
    return controller == null
        ? const SizedBox.shrink()
        : CameraPreview(controller);
  }

  @override
  Future<String> takePicture() async {
    final controller = _controller!;
    if (controller.value.isStreamingImages) await controller.stopImageStream();
    return (await controller.takePicture()).path;
  }

  @override
  Future<void> stop() async {
    final controller = _controller;
    _controller = null;
    await controller?.dispose();
  }
}
