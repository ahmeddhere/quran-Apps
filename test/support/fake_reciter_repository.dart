import 'package:quran_app/features/audio/domain/reciter.dart';
import 'package:quran_app/features/audio/domain/reciter_repository.dart';

/// [ReciterRepository] backed by a fixed, caller-supplied catalog.
class FakeReciterRepository implements ReciterRepository {
  final List<Reciter> reciters;

  const FakeReciterRepository(this.reciters);

  @override
  List<Reciter> getReciters() => reciters;

  @override
  Reciter? getReciterById(int id) {
    for (final reciter in reciters) {
      if (reciter.id == id) return reciter;
    }
    return null;
  }

  @override
  Reciter resolveActiveReciter(String lastReciterKey) {
    final id = int.tryParse(lastReciterKey);
    final saved = id == null ? null : getReciterById(id);
    return saved ?? reciters.first;
  }
}
