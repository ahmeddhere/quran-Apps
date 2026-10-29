// The daily reminder's time follows the reader's Wird — see
// ScrollingMode.reminderMinutes — rather than being picked by hand.

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/features/settings/domain/scrolling_mode.dart';

void main() {
  test('each Wird is reminded ahead of 6:00 PM by how long it takes', () {
    expect(ScrollingMode.juz.reminderMinutes, 17 * 60 + 30); // 5:30 PM
    expect(ScrollingMode.labaJuz.reminderMinutes, 17 * 60); // 5:00 PM
    expect(ScrollingMode.sedexJuz.reminderMinutes, 16 * 60 + 30); // 4:30 PM
    expect(ScrollingMode.xisbi.reminderMinutes, 17 * 60 + 45); // 5:45 PM
    expect(ScrollingMode.jalad.reminderMinutes, 16 * 60); // 4:00 PM
  });

  test('a Thuluth is reminded in the morning, at 6:00 AM', () {
    expect(ScrollingMode.thuluth.reminderMinutes, 6 * 60);
  });
}
