import 'dart:async';

import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';

const _blbName = 'ব্যাকটেরিয়াল লিফ ব্লাইট';
const _noUrea = 'ইউরিয়া বাড়াবেন না';

class S5Page extends StatefulWidget {
  const S5Page({super.key});

  @override
  State<S5Page> createState() => _S5PageState();
}

class _S5PageState extends State<S5Page> {
  final List<int> _latenciesMs = [];
  bool _running = false;

  int? get _medianMs {
    if (_latenciesMs.isEmpty) return null;
    final sorted = List<int>.from(_latenciesMs)..sort();
    return sorted[sorted.length ~/ 2];
  }

  Future<void> _runOnce() async {
    final stopwatch = Stopwatch()..start();
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => _AudioRoute(onFirstPlaying: () => stopwatch.stop())),
    );
    _latenciesMs.add(stopwatch.elapsedMilliseconds);
  }

  Future<void> _run20() async {
    setState(() => _running = true);
    _latenciesMs.clear();
    for (var i = 0; i < 20; i++) {
      await _runOnce();
      if (mounted) setState(() {});
    }
    setState(() => _running = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('S5 — Bangla rendering and audio start')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('System font, check conjuncts:', style: TextStyle(fontSize: 14, color: Colors.grey)),
            const SizedBox(height: 12),
            const Text(_blbName, style: TextStyle(fontSize: 28)),
            const SizedBox(height: 12),
            const Text(_noUrea, style: TextStyle(fontSize: 28)),
            const SizedBox(height: 32),
            ElevatedButton(
              onPressed: _running ? null : _run20,
              child: Text(_running ? 'Running…' : 'Run 20x: push route, play sample.opus, measure latency'),
            ),
            const SizedBox(height: 16),
            Text('samples: ${_latenciesMs.length}/20'),
            Text('latencies (ms): $_latenciesMs'),
            if (_medianMs != null) Text('median: $_medianMs ms  (criterion: < 300 ms)'),
          ],
        ),
      ),
    );
  }
}

class _AudioRoute extends StatefulWidget {
  const _AudioRoute({required this.onFirstPlaying});

  final VoidCallback onFirstPlaying;

  @override
  State<_AudioRoute> createState() => _AudioRouteState();
}

class _AudioRouteState extends State<_AudioRoute> {
  final _player = AudioPlayer();
  StreamSubscription<PlayerState>? _sub;
  bool _fired = false;

  @override
  void initState() {
    super.initState();
    _sub = _player.playerStateStream.listen((state) {
      if (!_fired && state.playing) {
        _fired = true;
        widget.onFirstPlaying();
        if (mounted) Navigator.of(context).pop();
      }
    });
    _player.setAsset('assets/sample.opus').then((_) => _player.play());
  }

  @override
  void dispose() {
    _sub?.cancel();
    _player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const Scaffold(body: Center(child: CircularProgressIndicator()));
}
