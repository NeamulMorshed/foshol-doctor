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

// "has been sent", "was sent", "is being sent", "will be sent", "I sent", "sent it",
// "will let you know", "will answer", "will contact", "will call". "পাঠানো" alone is
// too wide: the pack rightly says "sent photos" (ui.capture.clear_sent,
// ui.capture.storage_low) and "waiting to send" (ui.sync.waiting), so only its
// "was / is / will be sent" forms count. The call-centre imperatives ("ফোন করুন",
// "কল করুন") ask the farmer to call; they promise nothing and must not match.
const _promises = [
  'পাঠানো হয়েছে',
  'পাঠানো হলো',
  'পাঠানো হচ্ছে',
  'পাঠানো হবে',
  'পাঠিয়েছি',
  'পাঠিয়ে দিয়েছি',
  'জানাবেন',
  'উত্তর দেবেন',
  'উত্তর দেবে',
  'যোগাযোগ করবে',
  'যোগাযোগ করবেন',
  'ফোন করবে',
  'ফোন করবেন',
  // "I / we will call / contact": the first-person forms (করব, করবো) as well.
  'ফোন করব',
  'যোগাযোগ করব',
];

// Lines the scan must let through: asking the farmer to call, and the photos already
// sent.
const _allowed = [
  'কল সেন্টারে ফোন করুন',
  'কল করুন',
  'পাঠানো ছবি মুছুন',
  'কিছু তথ্য পাঠানোর অপেক্ষায় আছে।',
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
    for (final line in [
      'আপনার ছবি বিশেষজ্ঞের কাছে পাঠানো হলো',
      'একজন কৃষি কর্মকর্তা আপনার সাথে যোগাযোগ করবেন',
      'আমরা আপনাকে ফোন করবো',
      'কেউ আপনাকে ফোন করবে',
    ]) {
      expect(_promises.where(line.contains), isNotEmpty, reason: line);
    }
  });

  test(
    'asking the farmer to call, or naming sent photos, is not a promise',
    () {
      for (final line in _allowed) {
        expect(_promises.where(line.contains), isEmpty, reason: line);
      }
    },
  );
}
