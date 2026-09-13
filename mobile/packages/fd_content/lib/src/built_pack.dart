import 'package:fd_application/fd_application.dart';
import 'package:fd_domain/fd_domain.dart';

import 'pack_source.dart';

// One built pack version, format 1 (content/src/fasol_content/build.py). This adapter
// owns the mapping from the pack's JSON to domain rules and presentation copy
// (amendment-01 rev 2 §3.4).
final class BuiltPack {
  BuiltPack._({
    required this.contentVersion,
    required this.packId,
    required this.version,
    required this.minAppVersion,
    required this.rules,
    required String? callCentre,
    required List<Place> districts,
    required Map<String, ProblemCopy> problems,
    required Map<String, Map<String, CopyLine>> lines,
    required Map<String, Uri> images,
    required DescribeCopy? describe,
  }) : _callCentre = callCentre,
       _districts = districts,
       _problems = problems,
       _lines = lines,
       _images = images,
       _describe = describe;

  static const format = 1;

  factory BuiltPack.parse(Map<String, Object?> json, PackSource source) {
    if (json['format'] != format) {
      throw FormatException('unsupported pack format: ${json['format']}');
    }
    final policy = _map(json['evidence_policy']);
    final problems = _map(json['problems']);
    final describe = json['describe'] == null ? null : _map(json['describe']);
    final images = <String, Uri>{};
    void keep(Object? photo) {
      if (photo == null) return;
      final p = _map(photo);
      images[p['key']! as String] = source.imageUri(p['file']! as String);
    }

    for (final p in problems.values) {
      ((_map(p)['gallery'] as List?) ?? const []).forEach(keep);
    }
    final askJson = [
      ...((policy['asks'] as List?) ?? const []),
      ?policy['default_ask'],
    ];
    for (final a in askJson) {
      keep(_map(a)['example']);
    }
    for (final s in describe == null ? const [] : _list(describe['symptoms'])) {
      keep(_map(s)['image']);
    }
    return BuiltPack._(
      contentVersion: json['content_version']! as String,
      packId: json['id']! as String,
      version: json['version']! as String,
      minAppVersion: json['min_app_version']! as String,
      rules: CaseRules(
        maxExtraAsks: policy['max_extra_asks']! as int,
        modelEligible: {
          for (final wire in _strings(policy['model_eligible']))
            EvidenceType.fromWire(wire),
        },
        treatments: [
          for (final t in _map(json['treatments']).values) _treatment(_map(t)),
        ],
        asks: [
          for (final a in (policy['asks'] as List?) ?? const []) _ask(_map(a)),
        ],
        defaultAsk: policy['default_ask'] == null
            ? null
            : _ask(_map(policy['default_ask'])),
        describe: describe == null ? null : _describeRules(describe),
        problemIds: _strings(json['problem_ids']),
      ),
      callCentre: json['call_centre'] as String?,
      districts: [
        for (final d in _list(json['locations']))
          _place(_map(d), const ['upazilas', 'unions']),
      ],
      problems: {
        for (final MapEntry(key: id, value: p) in problems.entries)
          id: _problem(id, _map(p), source),
      },
      lines: {
        for (final MapEntry(key: language, value: entries) in _map(
          json['strings'],
        ).entries)
          language: {
            for (final MapEntry(key: key, value: entry) in _map(
              entries,
            ).entries)
              key: _line(key, _map(entry), source),
          },
      },
      images: images,
      describe: describe == null ? null : _describeCopy(describe, source),
    );
  }

  final String contentVersion;
  final String packId;
  final String version;
  final String minAppVersion;
  final CaseRules rules;
  final String? _callCentre;
  final List<Place> _districts;
  final Map<String, ProblemCopy> _problems;
  final Map<String, Map<String, CopyLine>> _lines;
  final Map<String, Uri> _images;
  final DescribeCopy? _describe;
  final _copies = <String, PackCopy>{};

  // Null when the pack has no copy in that language.
  PackCopy? copy(String language) {
    final lines = _lines[language];
    if (lines == null) return null;
    return _copies[language] ??= PackCopy(
      contentVersion: contentVersion,
      language: language,
      callCentre: _callCentre,
      districts: _districts,
      lines: lines,
      problems: _problems,
      images: _images,
      describe: _describe,
    );
  }

  static TreatmentTemplate _treatment(Map<String, Object?> t) =>
      TreatmentTemplate(
        treatmentId: t['id']! as String,
        problemId: t['problem_id']! as String,
        steps: [
          for (final s in _list(t['steps'])) TreatmentStep.fromJson(_map(s)),
        ],
        doNotKeys: _strings(t['do_not_keys']),
        safetyKeys: t['safety_keys'] == null
            ? const []
            : _strings(t['safety_keys']),
        actWithinKey: t['act_within_key'] as String?,
        followUpDays: t['follow_up_days']! as int,
      );

  static EvidenceAsk _ask(Map<String, Object?> a) => EvidenceAsk(
    evidenceType: EvidenceType.fromWire(a['evidence_type']! as String),
    promptKey: a['prompt_key']! as String,
    exampleKey: a['example_key']! as String,
    between: a['between'] == null ? const {} : _strings(a['between']).toSet(),
  );

  static DescribeRules _describeRules(Map<String, Object?> d) => DescribeRules(
    floor: (d['floor']! as num).toDouble(),
    fairlySureAt: (d['fairly_sure_at']! as num).toDouble(),
    symptoms: [
      for (final s in _list(d['symptoms']))
        DescribeSymptom(
          id: _map(s)['id']! as String,
          part: _map(s)['part']! as String,
          scores: _numbers(_map(s)['scores']),
        ),
    ],
    questions: [
      for (final q in _list(d['questions']))
        DescribeQuestion(
          id: _map(q)['id']! as String,
          yes: _numbers(_map(q)['yes']),
          no: _numbers(_map(q)['no']),
        ),
    ],
  );

  static DescribeCopy _describeCopy(
    Map<String, Object?> d,
    PackSource source,
  ) => DescribeCopy(
    parts: [
      for (final p in _list(d['parts']))
        DescribePartCopy(
          id: _map(p)['id']! as String,
          nameKey: _map(p)['name_key']! as String,
          icon: DescribeIcon.fromWire(_map(p)['icon']! as String),
        ),
    ],
    symptoms: [
      for (final s in _list(d['symptoms']))
        DescribeSymptomCopy(
          id: _map(s)['id']! as String,
          part: _map(s)['part']! as String,
          nameKey: _map(s)['name_key']! as String,
          imageUri: source.imageUri(_map(_map(s)['image'])['file']! as String),
        ),
    ],
    questions: [
      for (final q in _list(d['questions']))
        DescribeQuestionCopy(
          id: _map(q)['id']! as String,
          key: _map(q)['key']! as String,
        ),
    ],
  );

  static Map<String, double> _numbers(Object? value) => {
    for (final MapEntry(:key, value: number)
        in ((value as Map?) ?? const {}).entries)
      key as String: (number as num).toDouble(),
  };

  static ProblemCopy _problem(
    String id,
    Map<String, Object?> p,
    PackSource source,
  ) => ProblemCopy(
    problemId: id,
    nameKey: p['name_key']! as String,
    typicalSignsKeys: _strings(p['typical_signs_keys']),
    lookAlikes: [
      for (final l in _list(p['look_alikes']))
        LookAlike(
          problemId: _map(l)['problem_id']! as String,
          whyKey: _map(l)['why_key']! as String,
        ),
    ],
    descriptionKey: p['description_key'] as String?,
    photos: [
      for (final photo in (p['gallery'] as List?) ?? const [])
        GalleryPhoto(
          key: _map(photo)['key']! as String,
          problemId: id,
          imageUri: source.imageUri(_map(photo)['file']! as String),
          credit: '${_map(photo)['credit']} (${_map(photo)['licence']})',
        ),
    ],
  );

  // childLevels names the list under each level: districts hold upazilas, upazilas
  // hold unions, unions hold nothing.
  static Place _place(Map<String, Object?> json, List<String> childLevels) =>
      Place(
        id: json['id']! as String,
        nameKey: json['name_key']! as String,
        children: childLevels.isEmpty
            ? const []
            : [
                for (final child in _list(json[childLevels.first]))
                  _place(_map(child), childLevels.sublist(1)),
              ],
      );

  static CopyLine _line(
    String key,
    Map<String, Object?> entry,
    PackSource source,
  ) {
    final audio = _map(entry['audio']);
    final file = audio['file'] as String?;
    return CopyLine(
      key: key,
      text: entry['text']! as String,
      audioUri: file == null ? null : source.audioUri(file),
      placeholderAudio: audio['source'] == 'tts-placeholder',
    );
  }

  static Map<String, Object?> _map(Object? value) =>
      (value! as Map).cast<String, Object?>();

  static List<Object?> _list(Object? value) => (value! as List).cast<Object?>();

  static List<String> _strings(Object? value) =>
      (value! as List).cast<String>();
}
