// Subac AI asks how many people first: one is the reader with the reciter,
// more opens a group room. The group start screen then asks a name and the
// Juz' (or Surah) from–to for a room of that many, or a code to join.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:quran_app/features/quran/domain/juz.dart';
import 'package:quran_app/features/quran/domain/quran_metadata_repository.dart';
import 'package:quran_app/features/quran/domain/surah.dart';
import 'package:quran_app/features/subac/group/group_subac_rooms_client.dart';
import 'package:quran_app/features/subac/group/presentation/group_subac_start_screen.dart';
import 'package:quran_app/features/subac/group/presentation/subac_people_sheet.dart';

import '../../support/fake_quran_metadata_repository.dart';

const _naba = Surah(
  number: 78,
  arabicName: 'النبأ',
  transliteration: "An-Naba'",
  meaning: 'The Tidings',
  ayahCount: 40,
  revelationType: RevelationType.meccan,
  startPage: 582,
);

const _juz30 = Juz(
  number: 30,
  startPage: 582,
  endPage: 604,
  startSurahId: 78,
  startAyahNumber: 1,
);

void main() {
  late List<Map<String, Object?>> posted;

  Future<void> pump(WidgetTester tester, Widget screen) async {
    await tester.pumpWidget(
      Provider<QuranMetadataRepository>.value(
        value: const FakeQuranMetadataRepository([_naba], juzList: [_juz30]),
        child: MaterialApp(home: screen),
      ),
    );
  }

  GroupSubacRoomsClient rooms() {
    posted = [];
    return GroupSubacRoomsClient(
      baseUrl: 'https://example.org/subac',
      client: MockClient((request) async {
        // The screen opens the connection early with a GET; only the POSTs
        // carry what was chosen.
        if (request.method == 'GET') return http.Response('{"ok":true}', 200);
        posted.add((jsonDecode(request.body) as Map).cast<String, Object?>());
        // Stops short of the call: the screen shows the error and stays.
        return http.Response('{"error":"down"}', 503);
      }),
    );
  }

  testWidgets('the people sheet: one is alone, more is a group, or a code', (
    tester,
  ) async {
    final picked = <SubacPeopleChoice?>[];
    await pump(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () async =>
              picked.add(await SubacPeopleSheet.show(context)),
          child: const Text('open'),
        ),
      ),
    );

    Future<void> open() async {
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
    }

    await open();
    expect(find.text('How many people'), findsOneWidget);
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(picked.last, isA<SubacAlone>());

    await open();
    await tester.tap(find.text('4'));
    await tester.pump();
    expect(find.textContaining('A room for 4 people'), findsOneWidget);
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect((picked.last! as SubacTogether).people, 4);

    await open();
    await tester.tap(find.text('Have a code? Join'));
    await tester.pumpAndSettle();
    expect(picked.last, isA<SubacJoin>());
  });

  testWidgets('a room for 3: Juz from–to, a name needed, 3 sent', (
    tester,
  ) async {
    await pump(tester, GroupSubacStartScreen.create(rooms: rooms(), people: 3));
    expect(find.text('From'), findsOneWidget);
    expect(find.text('To'), findsOneWidget);
    expect(find.text('3 people'), findsOneWidget);

    final create = find.widgetWithText(FilledButton, 'Create a room');
    await tester.tap(create);
    await tester.pump();
    expect(find.text('Enter your name first.'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Axmed');
    await tester.tap(create);
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
    expect(posted, [
      {'name': 'Axmed', 'max_members': 3},
    ]);
    expect(
      find.text('Something went wrong on the server. Try again.'),
      findsOneWidget,
    );
  });

  testWidgets('joining asks only a name and the code', (tester) async {
    await pump(tester, GroupSubacStartScreen.join(rooms: rooms()));
    expect(find.text('Code'), findsOneWidget);
    expect(find.text('Join'), findsOneWidget);
    expect(find.text('From'), findsNothing);
  });
}
