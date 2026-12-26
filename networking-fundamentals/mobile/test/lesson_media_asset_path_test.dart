import 'package:flutter_test/flutter_test.dart';
import 'package:networking_fundamentals/features/auth/courses/lesson_reader_screen.dart';

void main() {
  group('resolveLessonMediaAssetPath', () {
    test('maps content media path to bundled asset path', () {
      expect(resolveLessonMediaAssetPath('media/topologies-comparison.svg'),
          'assets/media/topologies-comparison.svg');
    });

    test('maps emulator asset URL to bundled asset path', () {
      expect(
        resolveLessonMediaAssetPath(
            'http://127.0.0.1:8081/v004/media/topologies-comparison.svg'),
        'assets/media/topologies-comparison.svg',
      );
    });

    test('keeps explicit assets path', () {
      expect(resolveLessonMediaAssetPath('assets/media/foo.png'),
          'assets/media/foo.png');
    });

    test('returns null for unknown remote URL', () {
      expect(resolveLessonMediaAssetPath('https://example.com/image.png'), isNull);
    });
  });
}
