import 'package:flutter_test/flutter_test.dart';
import 'package:textara/domain/entities/reader_location.dart';

void main() {
  group('ReaderLocation', () {
    test('positionLabel uses Chapter for EPUB (1-based)', () {
      const location = ReaderLocation(
        pageIndex: 2,
        totalPages: 10,
        isEpub: true,
      );
      expect(location.positionLabel, 'Chapter 3 of 10');
    });

    test('positionLabel uses the 1-based PDF page number', () {
      const first = ReaderLocation(pageIndex: 1, totalPages: 40, isEpub: false);
      expect(first.positionLabel, 'Page 1 of 40');

      const later = ReaderLocation(pageIndex: 5, totalPages: 40, isEpub: false);
      expect(later.positionLabel, 'Page 5 of 40');
    });

    test('progress clamps using pageIndex / totalPages', () {
      const location = ReaderLocation(pageIndex: 5, totalPages: 10);
      expect(location.progress, 0.5);
    });
  });
}
