import 'package:flutter/material.dart';

import 's1_page.dart';
import 's4_page.dart';
import 's5_page.dart';
import 's6_page.dart';

void main() {
  runApp(const SpikesApp());
}

class SpikesApp extends StatelessWidget {
  const SpikesApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Phase 0 spikes',
      home: const SpikePicker(),
    );
  }
}

class SpikePicker extends StatelessWidget {
  const SpikePicker({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Phase 0 spikes')),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ElevatedButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const S1Page()),
              ),
              child: const Text('S1 — live capture coaching'),
            ),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const S4Page()),
              ),
              child: const Text('S4 — background sync on battery-killer OEM'),
            ),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const S5Page()),
              ),
              child: const Text('S5 — Bangla rendering and audio start'),
            ),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const S6Page()),
              ),
              child: const Text('S6 — follow-up reminders'),
            ),
          ],
        ),
      ),
    );
  }
}
