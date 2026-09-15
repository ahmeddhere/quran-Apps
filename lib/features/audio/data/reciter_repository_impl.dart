import '../domain/reciter.dart';
import '../domain/reciter_repository.dart';
import 'everyayah_reciters.dart';

/// [ReciterRepository] backed by the vendored [EveryAyahReciters] catalog.
class ReciterRepositoryImpl implements ReciterRepository {
  const ReciterRepositoryImpl();

  @override
  List<Reciter> getReciters() => EveryAyahReciters.all;

  @override
  Reciter? getReciterById(int id) {
    for (final reciter in EveryAyahReciters.all) {
      if (reciter.id == id) return reciter;
    }
    return null;
  }

  @override
  Reciter resolveActiveReciter(String lastReciterKey) {
    final id = int.tryParse(lastReciterKey);
    final saved = id == null ? null : getReciterById(id);
    return saved ?? getReciters().first;
  }
}
