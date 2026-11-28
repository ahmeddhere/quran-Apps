import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/features/quran/presentation/widgets/reader_chrome_controller.dart';

void main() {
  test('a swipe (pointer down/up) never brings hidden bars back', () {
    fakeAsync((async) {
      final chrome = ReaderChromeController()..enableAutoHide();
      async.elapse(ReaderChromeController.autoHideDelay);
      expect(chrome.visible, isFalse);

      chrome.onPointerDown();
      expect(chrome.visible, isFalse);
      chrome.onPointerUp();
      async.elapse(const Duration(seconds: 5));
      expect(chrome.visible, isFalse);
    });
  });

  test('a tap shows the bars, then they hide after 5s idle', () {
    fakeAsync((async) {
      final chrome = ReaderChromeController()..enableAutoHide();
      async.elapse(ReaderChromeController.autoHideDelay);
      expect(chrome.visible, isFalse);

      chrome.show();
      expect(chrome.visible, isTrue);
      async.elapse(const Duration(milliseconds: 4900));
      expect(chrome.visible, isTrue);
      async.elapse(const Duration(milliseconds: 200));
      expect(chrome.visible, isFalse);
    });
  });

  test('a held finger keeps visible bars up until it lifts', () {
    fakeAsync((async) {
      final chrome = ReaderChromeController()..enableAutoHide();
      chrome.onPointerDown();
      async.elapse(const Duration(seconds: 10));
      expect(chrome.visible, isTrue);
      chrome.onPointerUp();
      async.elapse(ReaderChromeController.autoHideDelay);
      expect(chrome.visible, isFalse);
    });
  });
}
