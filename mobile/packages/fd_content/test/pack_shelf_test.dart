import 'dart:convert';
import 'dart:io';

import 'package:fd_application/fd_application.dart';
import 'package:fd_content/fd_content.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:test/test.dart';

const baselineVersion = 'fixture-rice@0.1.0';
final baseline = DirectoryPackSource(Directory('test/fixtures/baseline'));

// A copy of the baseline pack.json, changed, in its own temporary directory.
Future<DirectoryPackSource> variant(
  Map<String, Object?> Function(Map<String, Object?> pack) change,
) async {
  final dir = await Directory.systemTemp.createTemp('fd_pack');
  addTearDown(() => dir.delete(recursive: true));
  final json =
      jsonDecode(await baseline.readString('pack.json'))
          as Map<String, Object?>;
  await File('${dir.path}/pack.json').writeAsString(jsonEncode(change(json)));
  return DirectoryPackSource(dir);
}

Future<PackCopy> copyOf(
  PackShelf shelf, [
  String version = baselineVersion,
]) async => (await PackCatalogue(shelf).forVersion(version))!;

void main() {
  late PackShelf shelf;

  setUp(() async {
    shelf = await PackShelf.open([baseline], appVersion: '0.1.0');
  });

  test('the baseline is the active pack for rules and copy', () {
    expect(PackAgronomyRules(shelf).activeVersion, baselineVersion);
    expect(PackCatalogue(shelf).activeVersion, baselineVersion);
  });

  test('rules come from the evidence policy and the treatments', () async {
    final rules = (await PackAgronomyRules(shelf).forVersion(baselineVersion))!;

    expect(rules.modelEligible, {
      EvidenceType.leafCloseup,
      EvidenceType.lesionMargin,
    });
    expect(rules.maxExtraAsks, 3);
    final blb = rules.treatmentFor('bacterial_leaf_blight')!;
    expect(
      [for (final s in blb.steps) s.key],
      [
        'treatment.blb.step.drain',
        'treatment.blb.step.remove',
        'treatment.blb.step.copper',
      ],
    );
    expect(blb.steps.last.requiresWorkerConfirmation, isTrue);
    expect(blb.actWithinKey, 'treatment.blb.act_within');
    expect(rules.treatmentFor('brown_spot'), isNull);
  });

  test(
    'copy lines carry text, and whether their audio is a placeholder',
    () async {
      final copy = await copyOf(shelf);
      final line = copy.line('ui.home.diagnose_now')!;

      expect(line.text, 'এখনই রোগ দেখুন');
      expect(line.placeholderAudio, isTrue);
      expect(line.audioUri, isNull);
      expect(copy.line('ui.not.a_key'), isNull);
      expect(copy.callCentre, '16123');
      expect(copy.language, 'bn');
    },
  );

  test('problem copy lists typical signs and look-alikes', () async {
    final blb = (await copyOf(shelf)).problem('bacterial_leaf_blight')!;

    expect(blb.nameKey, 'problem.blb.name');
    expect(blb.typicalSignsKeys, ['problem.blb.sign.margin']);
    expect(
      [for (final l in blb.lookAlikes) (l.problemId, l.whyKey)],
      [('brown_spot', 'problem.blb.ruled_out.brown_spot')],
    );
  });

  test('locations are a district, upazila, union tree', () async {
    final [district] = (await copyOf(shelf)).districts;
    final [upazila] = district.children;

    expect(district.nameKey, 'loc.fixture_district');
    expect(
      [for (final u in upazila.children) u.id],
      ['fixture-union-1', 'fixture-union-2'],
    );
    expect(upazila.children.first.children, isEmpty);
  });

  test('a version that is not installed has no rules and no copy', () async {
    expect(
      await PackAgronomyRules(shelf).forVersion('fixture-rice@9.9.9'),
      isNull,
    );
    expect(await PackCatalogue(shelf).forVersion('fixture-rice@9.9.9'), isNull);
  });

  test('a recorded clip resolves inside its pack', () async {
    final sha = 'ab' * 32;
    final source = await variant((pack) {
      final bn = ((pack['strings']! as Map)['bn'] as Map)
          .cast<String, Object?>();
      bn['ui.home.tip'] = {
        'text': 'x',
        'audio': {
          'sha256': sha,
          'source': 'recorded',
          'file': 'audio/$sha.opus',
        },
      };
      return pack;
    });
    final copy = await copyOf(
      await PackShelf.open([source], appVersion: '0.1.0'),
    );

    expect(
      copy.line('ui.home.tip')!.audioUri,
      Uri.file('${source.root.path}/audio/$sha.opus'),
    );
    expect(copy.line('ui.home.tip')!.placeholderAudio, isFalse);
  });

  test(
    'the newest compatible pack becomes active; old versions stay',
    () async {
      final newer = await variant(
        (p) => {
          ...p,
          'version': '0.2.0',
          'content_version': 'fixture-rice@0.2.0',
        },
      );
      final needsNewerApp = await variant(
        (p) => {
          ...p,
          'version': '0.3.0',
          'content_version': 'fixture-rice@0.3.0',
          'min_app_version': '9.0.0',
        },
      );

      final s = await PackShelf.open([
        baseline,
        newer,
        needsNewerApp,
      ], appVersion: '0.1.0');

      expect(PackAgronomyRules(s).activeVersion, 'fixture-rice@0.2.0');
      expect(
        await PackAgronomyRules(s).forVersion(baselineVersion),
        isNotNull,
        reason: 'a case opened on 0.1.0 keeps its pack',
      );
    },
  );

  test('an unknown pack format is refused', () async {
    final future = await variant((p) => {...p, 'format': 2});
    expect(
      PackShelf.open([future], appVersion: '0.1.0'),
      throwsFormatException,
    );
  });

  test(
    'a corrupt installed pack is skipped; the baseline stays active',
    () async {
      final corrupt = await variant((p) => {...p, 'format': 2});

      final s = await PackShelf.open([baseline, corrupt], appVersion: '0.1.0');

      expect(PackAgronomyRules(s).activeVersion, baselineVersion);
    },
  );

  test('problems carry a description and their gallery photos', () async {
    final blb = (await copyOf(shelf)).problem('bacterial_leaf_blight')!;

    expect(blb.descriptionKey, 'problem.blb.description');
    expect(
      [for (final p in blb.photos) p.key],
      ['photo.blb.1', 'photo.blb.2', 'photo.blb.3', 'photo.blb.4'],
    );
    expect(blb.photos.first.problemId, 'bacterial_leaf_blight');
    expect(
      blb.photos.first.imageUri.path,
      matches(RegExp(r'/images/[0-9a-f]{64}\.jpg$')),
    );
    expect(blb.photos.first.credit, endsWith('(CC BY 3.0 US)'));
  });

  test('every gallery photo the baseline lists is in the fixture', () async {
    final copy = await copyOf(shelf);

    expect(copy.gallery, hasLength(9));
    for (final photo in copy.gallery) {
      expect(
        File.fromUri(photo.imageUri).existsSync(),
        isTrue,
        reason: photo.key,
      );
    }
  });

  test('the gallery takes each disease in turn', () async {
    final copy = await copyOf(shelf);

    expect(
      [for (final p in copy.gallery.take(4)) p.problemId],
      [
        'bacterial_leaf_blight',
        'brown_spot',
        'tungro',
        'bacterial_leaf_blight',
      ],
    );
  });

  test(
    'rules carry the asks, the describe rules and the problem ids',
    () async {
      final rules = (await PackAgronomyRules(
        shelf,
      ).forVersion(baselineVersion))!;

      final margin = rules.asks.single;
      expect(margin.between, {'bacterial_leaf_blight', 'brown_spot'});
      expect(margin.evidenceType, EvidenceType.lesionMargin);
      expect(rules.defaultAsk!.evidenceType, EvidenceType.leafCloseup);
      expect(
        [for (final q in rules.describe!.questions) q.id],
        ['spread_fast', 'neighbours_affected', 'rain_or_flood'],
      );
      expect(rules.describe!.symptom('stunted')!.part, 'whole_plant');
      expect(
        rules.problemIds,
        containsAll(['bacterial_leaf_blight', 'healthy', 'not_rice_leaf']),
      );
    },
  );

  test("copy has each ask's example photo and the describe pictures", () async {
    final copy = await copyOf(shelf);
    final rules = (await PackAgronomyRules(shelf).forVersion(baselineVersion))!;

    final example = copy.imageUri(rules.asks.single.exampleKey)!;
    expect(File.fromUri(example).existsSync(), isTrue);
    final describe = copy.describe!;
    expect(
      [for (final p in describe.parts) p.icon],
      [DescribeIcon.leaf, DescribeIcon.wholePlant],
    );
    expect(
      [for (final s in describe.symptomsFor('leaf')) s.id],
      ['margin_streaks', 'brown_spots', 'yellow_orange'],
    );
    expect(
      File.fromUri(
        describe.symptomsFor('whole_plant').single.imageUri,
      ).existsSync(),
      isTrue,
    );
    expect(copy.line('ask.lesion_margin'), isNotNull);
  });

  test(
    'a pack from before Phase 2b has no asks and no describe path',
    () async {
      final older = await variant(
        (pack) => {
          ...pack,
          'evidence_policy': {
            'model_eligible': ['leaf_closeup'],
            'max_extra_asks': 3,
          },
        }..remove('describe'),
      );
      final olderShelf = await PackShelf.open([older], appVersion: '0.1.0');

      final rules = (await PackAgronomyRules(
        olderShelf,
      ).forVersion(baselineVersion))!;
      expect(rules.asks, isEmpty);
      expect(rules.defaultAsk, isNull);
      expect(rules.describe, isNull);
      expect((await copyOf(olderShelf)).describe, isNull);
    },
  );
}
