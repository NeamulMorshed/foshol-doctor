import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';

import 'frame_quality.dart';

late List<CameraDescription> _cameras;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  _cameras = await availableCameras();
  runApp(const S1App());
}

class S1App extends StatelessWidget {
  const S1App({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'S1 — live capture coaching',
      home: const S1Page(),
    );
  }
}

class S1Page extends StatefulWidget {
  const S1Page({super.key});

  @override
  State<S1Page> createState() => _S1PageState();
}

class _S1PageState extends State<S1Page> {
  CameraController? _controller;
  FrameQuality? _latest;
  final List<int> _analysisMicros = [];
  int _framesAnalysed = 0;
  DateTime _fpsWindowStart = DateTime.now();
  int _fpsWindowFrames = 0;
  double _fps = 0;
  String _error = '';

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    if (_cameras.isEmpty) {
      setState(() => _error = 'No camera reported by availableCameras()');
      return;
    }
    final controller = CameraController(
      _cameras.first,
      ResolutionPreset.medium,
      enableAudio: false,
      imageFormatGroup: ImageFormatGroup.yuv420,
    );
    try {
      await controller.initialize();
    } catch (e) {
      setState(() => _error = 'initialize() failed: $e');
      return;
    }
    _controller = controller;
    _fpsWindowStart = DateTime.now();

    await controller.startImageStream((CameraImage image) {
      final y = image.planes.first;
      final plane = LumaPlane(
        bytes: y.bytes,
        width: image.width,
        height: image.height,
        rowStride: y.bytesPerRow,
      );
      final watch = Stopwatch()..start();
      final quality = FrameQuality.measure(plane, step: 4);
      _analysisMicros.add(watch.elapsedMicroseconds);
      _framesAnalysed++;
      _fpsWindowFrames++;

      final now = DateTime.now();
      final elapsed = now.difference(_fpsWindowStart).inMilliseconds;
      if (elapsed >= 1000) {
        _fps = _fpsWindowFrames * 1000 / elapsed;
        _fpsWindowFrames = 0;
        _fpsWindowStart = now;
      }

      if (mounted) setState(() => _latest = quality);
    });

    setState(() {});
  }

  int _p95Micros() {
    if (_analysisMicros.isEmpty) return 0;
    final sorted = List<int>.from(_analysisMicros)..sort();
    final index = ((sorted.length - 1) * 0.95).round();
    return sorted[index];
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    final quality = _latest;
    return Scaffold(
      appBar: AppBar(title: const Text('S1 — live capture coaching')),
      body: Column(
        children: [
          if (controller != null && controller.value.isInitialized)
            AspectRatio(
              aspectRatio: controller.value.aspectRatio,
              child: CameraPreview(controller),
            )
          else
            Expanded(child: Center(child: Text(_error.isEmpty ? 'starting camera…' : _error))),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('analysed frames/s: ${_fps.toStringAsFixed(1)}'),
                Text('frames analysed: $_framesAnalysed'),
                Text('p95 analysis time: ${(_p95Micros() / 1000).toStringAsFixed(2)} ms'),
                if (quality != null) ...[
                  Text('sharpness: ${quality.sharpness.toStringAsFixed(1)}'),
                  Text('mean luma: ${quality.meanLuma.toStringAsFixed(1)}'),
                  Text('glare fraction: ${quality.glareFraction.toStringAsFixed(3)}'),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
