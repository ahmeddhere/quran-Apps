// The group Subac screen on one phone of an in-memory room: the lobby with
// the code and who is in, the host's Start, the turn banner and Done, the
// microphone following the turns, and the summary at the end.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quran_app/features/audio/domain/ayah_position.dart';
import 'package:quran_app/features/quran/domain/quran_metadata_repository.dart';
import 'package:quran_app/features/quran/domain/surah.dart';
import 'package:quran_app/features/subac/group/group_subac_controller.dart';
import 'package:quran_app/features/subac/group/group_subac_room.dart';
import 'package:quran_app/features/subac/group/presentation/group_subac_session_screen.dart';

import '../../support/fake_quran_metadata_repository.dart';
import 'group_subac_hub.dart';

class _FakeMic implements GroupSubacMic {
  final calls = <bool>[];

  @override
  bool isMicrophoneEnabled = false;

  @override
  Future<void> setMicrophone({required bool on}) async {
    calls.add(on);
    isMicrophoneEnabled = on;
  }
}

const _mulk = Surah(
  number: 67,
  arabicName: 'الملك',
  transliteration: 'Al-Mulk',
  meaning: 'The Sovereignty',
  ayahCount: 3,
  revelationType: RevelationType.meccan,
  startPage: 562,
);

void main() {
  late GroupSubacHub hub;
  late _FakeMic mic;
  late GroupSubacController cali;

  Future<GroupSubacController> pumpHost(WidgetTester tester) async {
    hub = GroupSubacHub();
    mic = _FakeMic();
    final axmed = GroupSubacController.host(
      hub.connect('a', 'Axmed'),
      name: 'Axmed',
      ayahs: [for (var a = 1; a <= 3; a++) AyahPosition(67, a)],
    );
    await tester.pumpWidget(
      Provider<QuranMetadataRepository>.value(
        value: const FakeQuranMetadataRepository([_mulk]),
        child: MaterialApp(
          home: GroupSubacSessionScreen(
            controller: axmed,
            mic: mic,
            code: 'K7M2QX',
            opensMushaf: false,
          ),
        ),
      ),
    );
    return axmed;
  }

  Future<void> settle(WidgetTester tester) async {
    await tester.runAsync(pumpEventQueue);
    await tester.pump();
  }

  tearDown(() => cali.dispose());

  testWidgets('the lobby shows the code, who is in, and Start once two are', (
    tester,
  ) async {
    await pumpHost(tester);
    cali = GroupSubacController.join(hub.connect('c', 'Cali'));
    expect(find.text('K7M2QX'), findsOneWidget);
    expect(find.text('Axmed (you)'), findsOneWidget);
    expect(find.text('Host'), findsOneWidget);

    await settle(tester);
    expect(find.text('Cali'), findsOneWidget);
    final start = find.widgetWithText(FilledButton, 'Start');
    expect(tester.widget<FilledButton>(start).onPressed, isNotNull);
  });

  testWidgets('turns show on the banner and the mic follows them', (
    tester,
  ) async {
    await pumpHost(tester);
    cali = GroupSubacController.join(hub.connect('c', 'Cali'));
    await settle(tester);

    await tester.tap(find.widgetWithText(FilledButton, 'Start'));
    await settle(tester);
    expect(find.text('Your turn'), findsOneWidget);
    expect(find.text('Al-Mulk, ayah 1'), findsOneWidget);
    expect(mic.isMicrophoneEnabled, isTrue);

    await tester.tap(find.widgetWithText(OutlinedButton, 'Done'));
    await settle(tester);
    expect(find.text("Cali's turn"), findsOneWidget);
    expect(find.text('Al-Mulk, ayah 2'), findsOneWidget);
    expect(mic.isMicrophoneEnabled, isFalse);
    expect(find.widgetWithText(OutlinedButton, 'Skip'), findsOneWidget);

    cali.finishMyTurn(null);
    await settle(tester);
    expect(find.text('Your turn'), findsOneWidget);
    expect(find.text('Al-Mulk, ayah 3'), findsOneWidget);

    await tester.tap(find.widgetWithText(OutlinedButton, 'Done'));
    await settle(tester);
    expect(find.text('Finished'), findsOneWidget);
    expect(mic.calls.last, isFalse);
  });

  testWidgets('back asks before leaving a running session', (tester) async {
    await pumpHost(tester);
    cali = GroupSubacController.join(hub.connect('c', 'Cali'));
    await settle(tester);

    final dynamic state = tester.state(find.byType(Navigator));
    await (state as NavigatorState).maybePop();
    await tester.pumpAndSettle();
    expect(find.text('Leave the session?'), findsOneWidget);
    await tester.tap(find.text('Stay'));
    await tester.pumpAndSettle();
    expect(find.byType(GroupSubacSessionScreen), findsOneWidget);
  });
}
