import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/features/audio/domain/insufficient_storage_exception.dart';
import 'package:quran_app/features/audio/domain/storage_checker.dart';

import 'support/fake_free_space_provider.dart';

void main() {
  group('hasEnoughSpace', () {
    test(
      'is true when free space covers the need plus the safety margin',
      () async {
        final checker = StorageChecker(
          freeSpaceProvider: FakeFreeSpaceProvider(200 * 1024 * 1024),
          path: '/downloads',
        );
        expect(await checker.hasEnoughSpace(100 * 1024 * 1024), isTrue);
      },
    );

    test('is false when free space is short of the need', () async {
      final checker = StorageChecker(
        freeSpaceProvider: FakeFreeSpaceProvider(50 * 1024 * 1024),
        path: '/downloads',
      );
      expect(await checker.hasEnoughSpace(100 * 1024 * 1024), isFalse);
    });

    test(
      'is false when free space covers the need but not the safety margin',
      () async {
        final checker = StorageChecker(
          freeSpaceProvider: FakeFreeSpaceProvider(105 * 1024 * 1024),
          path: '/downloads',
        );
        expect(await checker.hasEnoughSpace(100 * 1024 * 1024), isFalse);
      },
    );
  });

  group('ensureEnoughSpace', () {
    test('completes silently when there is enough space', () async {
      final checker = StorageChecker(
        freeSpaceProvider: FakeFreeSpaceProvider(200 * 1024 * 1024),
        path: '/downloads',
      );
      await expectLater(checker.ensureEnoughSpace(1024), completes);
    });

    test(
      'throws InsufficientStorageException, carrying both figures, when short',
      () async {
        final checker = StorageChecker(
          freeSpaceProvider: FakeFreeSpaceProvider(10 * 1024 * 1024),
          path: '/downloads',
          safetyMarginBytes: 0,
        );

        await expectLater(
          checker.ensureEnoughSpace(100 * 1024 * 1024),
          throwsA(
            isA<InsufficientStorageException>()
                .having((e) => e.bytesNeeded, 'bytesNeeded', 100 * 1024 * 1024)
                .having(
                  (e) => e.bytesAvailable,
                  'bytesAvailable',
                  10 * 1024 * 1024,
                ),
          ),
        );
      },
    );

    test('the exception message is a clear, ready-to-show sentence', () {
      const exception = InsufficientStorageException(
        bytesNeeded: 100 * 1024 * 1024,
        bytesAvailable: 10 * 1024 * 1024,
      );
      expect(exception.message, contains('Not enough storage'));
      expect(exception.message, contains('100.0 MB'));
      expect(exception.message, contains('10.0 MB'));
    });
  });
}
