import 'package:fd_domain/fd_domain.dart';
import 'package:test/test.dart';

void main() {
  test('asks for more until three photos are marked', () {
    expect(GalleryMatch.decide(const []), const GalleryNeedsMarks(3));
    expect(
      GalleryMatch.decide(const ['blb', 'blb']),
      const GalleryNeedsMarks(1),
    );
  });

  test('three marks of one disease point to it', () {
    expect(
      GalleryMatch.decide(const ['blb', 'blb', 'blb']),
      const GalleryPointsTo('blb'),
    );
  });

  test('the disease with the most marks wins', () {
    expect(
      GalleryMatch.decide(const ['blb', 'brown_spot', 'blb']),
      const GalleryPointsTo('blb'),
    );
  });

  test('marks past three count too', () {
    expect(
      GalleryMatch.decide(const [
        'brown_spot',
        'blb',
        'brown_spot',
        'blb',
        'brown_spot',
      ]),
      const GalleryPointsTo('brown_spot'),
    );
  });

  test('three different diseases are a tie, first-marked first', () {
    expect(
      GalleryMatch.decide(const ['tungro', 'blb', 'brown_spot']),
      GalleryTie(const ['tungro', 'blb', 'brown_spot']),
    );
  });

  test('a tie leaves out the diseases with fewer marks', () {
    expect(
      GalleryMatch.decide(const [
        'blb',
        'brown_spot',
        'brown_spot',
        'blb',
        'tungro',
      ]),
      GalleryTie(const ['blb', 'brown_spot']),
    );
  });
}
