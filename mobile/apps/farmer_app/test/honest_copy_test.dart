import 'dart:io';

import 'package:fd_content/fd_content.dart';
import 'package:fd_farmer_ui/fd_farmer_ui.dart';
import 'package:flutter_test/flutter_test.dart';

// Until Phase 2c routes cases to a named person, no Phase 2b line promises one (phase-2b
// decision P2b-1): nothing says it was sent, or that someone will reply.
const _phase2bPrefixes = [
  'ui.provisional.',
  'ui.ask.',
  'ui.incidence.',
  'ui.urgency.',
  'ui.unsure.',
  'ui.oos.',
  'ui.dispute.',
  'ui.start.',
  'ui.describe.',
  'ui.follow_up.',
  'ui.outcome.',
  'ui.notify.',
  'ui.home.follow_up_due',
  'ui.result.not_right',
  'ui.result.widespread',
  'ui.result.provisional',
  'ui.capture.denied_describe',
];

// "sent", "I sent", "sent it", "will let you know", "will answer".
const _promises = [
  'পাঠানো হয়েছে',
  'পাঠিয়েছি',
  'পাঠিয়ে দিয়েছি',
  'জানাবেন',
  'উত্তর দেবেন',
  'উত্তর দেবে',
];

void main() {
  test(
    'no Phase 2b line promises a person before Phase 2c routes cases',
    () async {
      final shelf = await PackShelf.open([
        DirectoryPackSource(
          Directory('../../packages/fd_content/test/fixtures/baseline'),
        ),
      ], appVersion: '0.1.0');
      final copy = (await PackCatalogue(
        shelf,
      ).forVersion(shelf.active.contentVersion))!;
      final keys = [
        for (final key in UiKeys.all)
          if (_phase2bPrefixes.any(key.startsWith)) key,
      ];

      expect(keys, hasLength(greaterThanOrEqualTo(62)));
      for (final key in keys) {
        final text = copy.line(key)!.text;
        expect(_promises.where(text.contains), isEmpty, reason: '$key: $text');
      }
    },
  );
}
