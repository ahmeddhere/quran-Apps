import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/features/audio/data/everyayah_reciters.dart';
import 'package:quran_app/features/audio/data/reciter_repository_impl.dart';
import 'package:quran_app/features/audio/domain/reciter.dart';

void main() {
  group('Reciter', () {
    test('can be created and stores every field correctly', () {
      const reciter = Reciter(
        id: 42,
        name: 'Test Reciter',
        baseUrl: 'https://everyayah.com/data/Test_Reciter_128kbps/',
        isGapless: true,
        hasGaplessAlternative: true,
        databaseName: 'test_reciter.db',
      );

      expect(reciter.id, 42);
      expect(reciter.name, 'Test Reciter');
      expect(
        reciter.baseUrl,
        'https://everyayah.com/data/Test_Reciter_128kbps/',
      );
      expect(reciter.isGapless, isTrue);
      expect(reciter.hasGaplessAlternative, isTrue);
      expect(reciter.databaseName, 'test_reciter.db');
    });

    test('hasGaplessAlternative and databaseName default when omitted', () {
      const reciter = Reciter(
        id: 1,
        name: 'Minimal Reciter',
        baseUrl: 'https://everyayah.com/data/Minimal_Reciter_64kbps/',
        isGapless: false,
      );

      expect(reciter.hasGaplessAlternative, isFalse);
      expect(reciter.databaseName, isNull);
    });

    test('two reciters with the same id are equal', () {
      const a = Reciter(
        id: 7,
        name: 'A',
        baseUrl: 'https://everyayah.com/data/A/',
        isGapless: false,
      );
      const b = Reciter(
        id: 7,
        name: 'B',
        baseUrl: 'https://everyayah.com/data/B/',
        isGapless: true,
      );

      expect(a, b);
      expect(a.hashCode, b.hashCode);
    });
  });

  group('EveryAyahReciters', () {
    test('the default audio source base URL points at EveryAyah/data', () {
      expect(EveryAyahReciters.dataBaseUrl, 'https://everyayah.com/data/');
    });

    test('every reciter is served from EveryAyah/data', () {
      for (final reciter in EveryAyahReciters.all) {
        expect(
          reciter.baseUrl.startsWith(EveryAyahReciters.dataBaseUrl),
          isTrue,
          reason: '${reciter.name} baseUrl must be under EveryAyah/data',
        );
      }
    });

    test('catalog is not empty and ids are unique', () {
      expect(EveryAyahReciters.all, isNotEmpty);
      final ids = EveryAyahReciters.all.map((r) => r.id).toSet();
      expect(ids.length, EveryAyahReciters.all.length);
    });

    test('at least one reciter is a gapped EveryAyah reciter', () {
      final gapped = EveryAyahReciters.all.where(
        (r) =>
            !r.isGapless && r.baseUrl.startsWith(EveryAyahReciters.dataBaseUrl),
      );
      expect(gapped, isNotEmpty);
    });

    test('every EveryAyah reciter is gapped, not gapless', () {
      for (final reciter in EveryAyahReciters.all) {
        expect(
          reciter.isGapless,
          isFalse,
          reason: 'EveryAyah only hosts per-ayah files for ${reciter.name}',
        );
      }
    });

    test('one entry per reciter — no name appears twice', () {
      final names = EveryAyahReciters.all.map((r) => r.name).toList();
      expect(names.toSet().length, names.length);
    });

    test('is ordered A-Z by name, and id is exactly that position', () {
      final names = EveryAyahReciters.all.map((r) => r.name).toList();
      final sorted = [...names]
        ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
      expect(names, sorted);

      for (final (index, reciter) in EveryAyahReciters.all.indexed) {
        expect(reciter.id, index + 1, reason: reciter.name);
      }
    });
  });

  group('ReciterRepositoryImpl', () {
    const repository = ReciterRepositoryImpl();

    test('getReciters returns the full EveryAyah catalog', () {
      expect(repository.getReciters(), EveryAyahReciters.all);
    });

    test('getReciterById finds a known reciter', () {
      final first = EveryAyahReciters.all.first;
      expect(repository.getReciterById(first.id), first);
    });

    test('getReciterById returns null for an unknown id', () {
      expect(repository.getReciterById(-1), isNull);
    });

    group('resolveActiveReciter', () {
      test('restores the reciter saved as that id', () {
        final saved = EveryAyahReciters.all[1];
        expect(repository.resolveActiveReciter(saved.id.toString()), saved);
      });

      test('falls back to the catalog\'s first entry when nothing was ever '
          'saved', () {
        expect(
          repository.resolveActiveReciter(''),
          EveryAyahReciters.all.first,
        );
      });

      test('falls back to the first entry for an id no longer in the '
          'catalog', () {
        expect(
          repository.resolveActiveReciter('-1'),
          EveryAyahReciters.all.first,
        );
      });

      test('falls back to the first entry for an unparsable key', () {
        expect(
          repository.resolveActiveReciter('not-a-number'),
          EveryAyahReciters.all.first,
        );
      });

      test('never falls back over a real, non-default saved choice', () {
        final last = EveryAyahReciters.all.last;
        expect(
          repository.resolveActiveReciter(last.id.toString()),
          isNot(EveryAyahReciters.all.first),
        );
      });
    });
  });
}
