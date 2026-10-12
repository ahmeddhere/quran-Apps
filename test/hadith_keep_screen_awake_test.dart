// The Hadith reader holds the screen wakelock while it's open, the same as
// the Mushaf reader — see test/keep_screen_awake_test.dart for the widget's
// own generic behaviour (taken on mount, dropped on pop/backgrounding,
// untouched by rotation). This file only checks that HadithPage actually
// wires KeepScreenAwake in.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quran_app/features/hadith/domain/hadith.dart';
import 'package:quran_app/features/hadith/domain/hadith_book.dart';
import 'package:quran_app/features/hadith/domain/hadith_chapter.dart';
import 'package:quran_app/features/hadith/presentation/hadith_page.dart';
import 'package:quran_app/features/hadith/presentation/hadith_provider.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'package:wakelock_plus_platform_interface/wakelock_plus_platform_interface.dart';

import 'support/fake_hadith_repository.dart';

/// Stands in for the platform, recording what it was asked for — the same
/// double test/keep_screen_awake_test.dart uses.
class _RecordingWakelock extends WakelockPlusPlatformInterface {
  final List<bool> requests = <bool>[];
  bool _enabled = false;

  @override
  Future<void> toggle({required bool enable}) async {
    requests.add(enable);
    _enabled = enable;
  }

  @override
  Future<bool> get enabled async => _enabled;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _RecordingWakelock platform;

  setUp(() {
    platform = _RecordingWakelock();
    wakelockPlusPlatformInstance = platform;
  });

  tearDown(() {
    wakelockPlusPlatformInstance = WakelockPlusPlatformInterface.instance;
  });

  const bukhari = HadithBook(
    id: 1,
    slug: 'bukhari',
    nameAr: 'صحيح البخاري',
    nameEn: 'Sahih al-Bukhari',
    sortOrder: 1,
  );
  const revelation = HadithChapter(
    id: 10,
    bookId: 1,
    chapterNumber: 1,
    titleAr: 'بدء الوحى',
    titleEn: 'Revelation',
  );
  const hadith1 = Hadith(
    id: 100,
    bookId: 1,
    chapterId: 10,
    hadithNumber: 1,
    reference: 'Sahih al-Bukhari 1',
    inBookReference: 'Book 1, Hadith 1',
    narrator: "'Umar bin Al-Khattab",
    arabicText: 'إنما الأعمال بالنيات',
    translationText: 'Actions are judged by intentions.',
    grade: null,
  );

  Widget buildApp() {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) => HadithProvider(
            FakeHadithRepository(
              books: const [bukhari],
              chapters: const [revelation],
              hadiths: const [hadith1],
            ),
            books: const [bukhari],
          ),
        ),
      ],
      child: MaterialApp(
        home: HadithPage(
          book: bukhari,
          initialHadithId: hadith1.id,
          onSwitchDestination: (_) {},
        ),
      ),
    );
  }

  testWidgets('opening a hadith holds the screen awake', (tester) async {
    await tester.pumpWidget(buildApp());
    await tester.pumpAndSettle();

    expect(platform.requests, [true]);
    expect(await platform.enabled, isTrue);
  });

  testWidgets('leaving the reader releases it', (tester) async {
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigator,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => MultiProvider(
                  providers: [
                    ChangeNotifierProvider(
                      create: (_) => HadithProvider(
                        FakeHadithRepository(
                          books: const [bukhari],
                          chapters: const [revelation],
                          hadiths: const [hadith1],
                        ),
                        books: const [bukhari],
                      ),
                    ),
                  ],
                  child: HadithPage(
                    book: bukhari,
                    initialHadithId: hadith1.id,
                    onSwitchDestination: (_) {},
                  ),
                ),
              ),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(platform.requests, [true]);

    navigator.currentState!.pop();
    await tester.pumpAndSettle();
    expect(platform.requests, [true, false]);
  });
}
