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
}
