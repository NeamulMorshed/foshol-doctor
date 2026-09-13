import 'dart:io';

import 'package:fd_content/fd_content.dart';
import 'package:fd_farmer_ui/fd_farmer_ui.dart';
import 'package:flutter_test/flutter_test.dart';

// Until Phase 2c routes cases to a named person, no line promises one (phase-2b decision
// P2b-1): nothing says it was sent, or that someone will reply. These prefixes named the
// Phase 2b ui.* keys this test used to scan on its own; kept below only to prove the
// fix-round-1 widening to the whole pack didn't drop them.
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
    'no line anywhere in the pack promises a person before Phase 2c routes cases',
    () async {
      final shelf = await PackShelf.open([
        DirectoryPackSource(
          Directory('../../packages/fd_content/test/fixtures/baseline'),
        ),
      ], appVersion: '0.1.0');
      final copy = (await PackCatalogue(
        shelf,
      ).forVersion(shelf.active.contentVersion))!;

      // Every key the pack carries copy for: every ui.* key a screen reads, and every
      // content key (asks, describe parts/questions/symptoms, problems, treatments,
      // locations, crop names) — not a prefix-filtered subset.
      final allKeys = copy.lineKeys.toList();
      expect(allKeys, hasLength(greaterThanOrEqualTo(180)));

      // The widening must not silently drop the Phase 2b ui.* keys this test covered
      // before fix round 1.
      final phase2bKeys = [
        for (final key in UiKeys.all)
          if (_phase2bPrefixes.any(key.startsWith)) key,
      ];
      expect(phase2bKeys, hasLength(greaterThanOrEqualTo(62)));
      expect(allKeys, containsAll(phase2bKeys));

      for (final key in allKeys) {
        final text = copy.line(key)!.text;
        expect(_promises.where(text.contains), isEmpty, reason: '$key: $text');
      }
    },
  );

  test('the promise scan would catch a planted phrase', () {
    // Proves the predicate above actually fires, not just that the pack happens to be
    // clean: feed it a synthetic line carrying a forbidden phrase.
    const planted = 'চিন্তা করবেন না, আমরা আপনাকে জানাবেন';
    expect(_promises.where(planted.contains), isNotEmpty);
  });
}
