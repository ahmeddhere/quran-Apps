import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/features/quran/presentation/tracking/ayah_tracker_item.dart';
import 'package:quran_app/features/quran/presentation/tracking/single_page_ayah_tracker_item.dart';

void main() {
  // Landscape Tafsiir: the next ayah's reveal must not be dropped for good
  // when the page's layout is not in hand at the first tick.
  test('a reveal with no layout yet is retried on the next tick', () {
    var layoutReady = false;
    final calls = <(int, int)>[];
    final item = SinglePageAyahTrackerItem(
      isReady: () => true,
      currentPage: () => 5,
      turnToPage: (_, {required animate}) {},
      requestRevealOnPage: (page, surah, ayah, {required animate}) {
        calls.add((surah, ayah));
        return layoutReady;
      },
    );

    bool tick() => item.reveal(
      page: 5,
      surah: 2,
      ayah: 30,
      intent: AyahRevealIntent.follow,
    );

    tick();
    tick();
    expect(calls, hasLength(2), reason: 'no layout: keeps trying');

    layoutReady = true;
    tick();
    tick();
    tick();
    expect(calls, hasLength(3), reason: 'sent once, then guarded');
  });
}
