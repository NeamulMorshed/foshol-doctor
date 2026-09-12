import 'package:fd_application/fd_application.dart';
import 'package:test/test.dart';

GalleryPhoto photo(String problemId, int n) => GalleryPhoto(
  key: 'photo.$problemId.$n',
  problemId: problemId,
  imageUri: Uri.parse('asset:photos/$problemId-$n.jpg'),
  credit: 'test',
);

ProblemCopy problem(String id, int photos) => ProblemCopy(
  problemId: id,
  nameKey: 'problem.$id.name',
  typicalSignsKeys: const ['problem.sign'],
  lookAlikes: const [],
  photos: [for (var n = 1; n <= photos; n++) photo(id, n)],
);

PackCopy copyWith(Map<String, ProblemCopy> problems) => PackCopy(
  contentVersion: 'p@1.0.0',
  language: 'bn',
  callCentre: null,
  districts: const [],
  lines: const {},
  problems: problems,
);

void main() {
  test('the gallery takes one photo from each problem in turn', () {
    final copy = copyWith({
      'a': problem('a', 3),
      'b': problem('b', 1),
      'c': problem('c', 0),
      'd': problem('d', 2),
    });

    expect(
      [for (final p in copy.gallery) p.key],
      [
        'photo.a.1',
        'photo.b.1',
        'photo.d.1',
        'photo.a.2',
        'photo.d.2',
        'photo.a.3',
      ],
    );
  });

  test('a pack without photos has an empty gallery', () {
    expect(copyWith({'a': problem('a', 0)}).gallery, isEmpty);
  });

  test(
    'a problem keeps its photos, and has no description unless the pack gives one',
    () {
      final a = problem('a', 2);

      expect(a.photos.map((p) => p.problemId), everyElement('a'));
      expect(a.descriptionKey, isNull);
    },
  );

  // PackCopy.problemIds (Task 4 controller ruling 1): the set of problem IDs
  // the content pack has material for, so bootstrap can pass it to the model
  // pack loader's contentProblemIds cross-check.
  test('problemIds returns every problem key in the pack', () {
    final copy = copyWith({
      'bacterial_leaf_blight': problem('bacterial_leaf_blight', 0),
      'brown_spot': problem('brown_spot', 0),
    });

    expect(copy.problemIds, {'bacterial_leaf_blight', 'brown_spot'});
  });

  test('a pack with no problems has an empty problemIds', () {
    expect(copyWith({}).problemIds, isEmpty);
  });

  test('pack images are found by key, and describe symptoms by part', () {
    final describe = DescribeCopy(
      parts: const [
        DescribePartCopy(
          id: 'leaf',
          nameKey: 'describe.part.leaf',
          icon: DescribeIcon.leaf,
        ),
        DescribePartCopy(
          id: 'whole_plant',
          nameKey: 'describe.part.whole_plant',
          icon: DescribeIcon.wholePlant,
        ),
      ],
      symptoms: [
        DescribeSymptomCopy(
          id: 'brown_spots',
          part: 'leaf',
          nameKey: 'describe.symptom.brown_spots',
          imageUri: Uri.parse('asset:a.jpg'),
        ),
        DescribeSymptomCopy(
          id: 'stunted',
          part: 'whole_plant',
          nameKey: 'describe.symptom.stunted',
          imageUri: Uri.parse('asset:b.jpg'),
        ),
      ],
      questions: const [
        DescribeQuestionCopy(id: 'spread_fast', key: 'describe.q.spread_fast'),
      ],
    );
    final copy = PackCopy(
      contentVersion: 'p@1.0.0',
      language: 'bn',
      callCentre: null,
      districts: const [],
      lines: const {},
      problems: const {},
      images: {'photo.blb.1': Uri.parse('asset:blb-1.jpg')},
      describe: describe,
    );

    expect(copy.imageUri('photo.blb.1'), Uri.parse('asset:blb-1.jpg'));
    expect(copy.imageUri('photo.none'), isNull);
    expect(
      [for (final s in copy.describe!.symptomsFor('leaf')) s.id],
      ['brown_spots'],
    );
    expect(DescribeIcon.fromWire('whole_plant'), DescribeIcon.wholePlant);
  });
}
