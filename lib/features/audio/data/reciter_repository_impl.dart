import '../domain/reciter.dart';
import '../domain/reciter_repository.dart';
import 'everyayah_reciters.dart';
import 'gapless_reciters.dart';
import 'recitation_timings.dart';

/// [ReciterRepository] backed by the vendored [EveryAyahReciters] catalog,
/// plus every [GaplessReciters] entry that [timings] has timings for — a
/// gapless reciter without them could not play a single ayah, so it is not
/// offered. Without [timings], the EveryAyah catalog alone.
///
/// Listed A–Z by name, except [GaplessReciters.sufiId] — the reciter most
/// readers come for — who leads the list whenever he is offered. Being first,
/// he is also the default on a device that has never chosen a reciter.
class ReciterRepositoryImpl implements ReciterRepository {
  final RecitationTimings? timings;

  const ReciterRepositoryImpl({this.timings});

  @override
  List<Reciter> getReciters() {
    final timings = this.timings;
    if (timings == null) return EveryAyahReciters.all;
    final ready = [
      for (final reciter in GaplessReciters.all)
        if (timings.hasTimings(reciter.id)) reciter,
    ];
    if (ready.isEmpty) return EveryAyahReciters.all;
    return [...EveryAyahReciters.all, ...ready]..sort(_featuredThenByName);
  }

  static int _featuredThenByName(Reciter a, Reciter b) {
    const featured = GaplessReciters.sufiId;
    if (a.id == featured || b.id == featured) {
      return a.id == featured ? (b.id == featured ? 0 : -1) : 1;
    }
    return a.name.toLowerCase().compareTo(b.name.toLowerCase());
  }

  @override
  Reciter? getReciterById(int id) {
    for (final reciter in getReciters()) {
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
