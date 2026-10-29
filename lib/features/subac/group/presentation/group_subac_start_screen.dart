import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../../core/widgets/section_header.dart';
import '../../../../core/widgets/sheet_body.dart';
import '../../../../l10n/l10n.dart';
import '../../../audio/domain/ayah_position.dart';
import '../../../quran/domain/quran_metadata_repository.dart';
import '../../../quran/domain/surah.dart';
import '../../../quran/presentation/quran_labels.dart';
import '../group_subac_controller.dart';
import '../group_subac_room.dart';
import '../group_subac_rooms_client.dart';
import '../group_subac_state.dart';
import 'group_subac_session_screen.dart';
import 'group_subac_strings.dart';

/// Where a group Subac begins: start one over a range — from one ayah to
/// another, for as many people as chosen — or join one by its code. Either
/// way the person gives the name the others will see.
class GroupSubacStartScreen extends StatefulWidget {
  /// Null: the real server.
  final GroupSubacRoomsClient? rooms;

  const GroupSubacStartScreen({super.key, this.rooms});

  @override
  State<GroupSubacStartScreen> createState() => _GroupSubacStartScreenState();
}

class _GroupSubacStartScreenState extends State<GroupSubacStartScreen> {
  late final GroupSubacRoomsClient _rooms =
      widget.rooms ?? GroupSubacRoomsClient();
  final _name = TextEditingController();
  final _code = TextEditingController();

  /// Al-Mulk, whole: a common Subac, short enough for a first go.
  int _fromSurah = 67;
  int _toSurah = 67;
  final _fromAyah = TextEditingController(text: '1');
  final _toAyah = TextEditingController(text: '30');
  int _capacity = GroupSubacState.maxCapacity;
  bool _busy = false;

  @override
  void dispose() {
    if (widget.rooms == null) _rooms.close();
    _name.dispose();
    _code.dispose();
    _fromAyah.dispose();
    _toAyah.dispose();
    super.dispose();
  }

  void _say(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  /// [open] reaches the server; [makeController] builds this phone's side
  /// once the call is joined.
  Future<void> _enter(
    Future<GroupSubacTicket> Function(String name) open,
    GroupSubacController Function(GroupSubacRoom room, String name)
    makeController,
  ) async {
    final t = GroupSubacStrings.of(context);
    final name = _name.text.trim();
    if (name.isEmpty) {
      _say(t.nameNeeded);
      return;
    }
    setState(() => _busy = true);
    try {
      final ticket = await open(name);
      final GroupSubacRoom room;
      try {
        room = await GroupSubacRoom.connect(
          url: ticket.url,
          token: ticket.token,
        );
      } on Object catch (e) {
        debugPrint('Group Subac: call failed ($e)');
        if (mounted) _say(t.callFailed);
        return;
      }
      if (!mounted) {
        await room.close();
        return;
      }
      final controller = makeController(room, name);
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => GroupSubacSessionScreen(
            controller: controller,
            mic: room,
            code: ticket.code,
          ),
        ),
      );
    } on GroupSubacRoomsException catch (e) {
      if (mounted) _say(t.error(e.error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// The ayahs from the chosen start to the chosen end, or null (and a
  /// message) when the end comes first. Ayah numbers past a Surah's last
  /// are taken as its last.
  List<AyahPosition>? _range(List<Surah> surahs) {
    Surah surah(int n) => surahs.firstWhere((s) => s.number == n);
    int ayahOf(TextEditingController field, Surah s) =>
        (int.tryParse(field.text) ?? 1).clamp(1, s.ayahCount);
    final from = AyahPosition(_fromSurah, ayahOf(_fromAyah, surah(_fromSurah)));
    final to = AyahPosition(_toSurah, ayahOf(_toAyah, surah(_toSurah)));
    if (to.surah < from.surah ||
        (to.surah == from.surah && to.ayah < from.ayah)) {
      _say(GroupSubacStrings.of(context).badRange);
      return null;
    }
    return [
      for (var n = from.surah; n <= to.surah; n++)
        for (
          var a = n == from.surah ? from.ayah : 1;
          a <= (n == to.surah ? to.ayah : surah(n).ayahCount);
          a++
        )
          AyahPosition(n, a),
    ];
  }

  void _create(List<Surah> surahs) {
    final ayahs = _range(surahs);
    if (ayahs == null) return;
    final capacity = _capacity;
    _enter(
      (name) => _rooms.create(name, maxMembers: capacity),
      (room, name) => GroupSubacController.host(
        room,
        name: name,
        ayahs: ayahs,
        capacity: capacity,
      ),
    );
  }

  /// A Surah picked for one end: its ayah field follows — the first ayah
  /// for the start, the last for the end.
  void _pickSurah(List<Surah> surahs, int number, {required bool start}) {
    final surah = surahs.firstWhere((s) => s.number == number);
    setState(() {
      if (start) {
        _fromSurah = number;
        _fromAyah.text = '1';
      } else {
        _toSurah = number;
        _toAyah.text = '${surah.ayahCount}';
      }
    });
  }

  Widget _end(GroupSubacStrings t, List<Surah> surahs, {required bool start}) {
    final l10n = context.l10n;
    return Row(
      children: [
        Expanded(
          flex: 3,
          child: DropdownButtonFormField<int>(
            initialValue: start ? _fromSurah : _toSurah,
            isExpanded: true,
            menuMaxHeight: 320,
            decoration: InputDecoration(labelText: start ? t.from : t.to),
            items: [
              for (final s in surahs)
                DropdownMenuItem(
                  value: s.number,
                  child: Text(
                    '${s.number}. ${s.localizedName(l10n)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: (v) {
              if (v != null) _pickSurah(surahs, v, start: start);
            },
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: TextField(
            controller: start ? _fromAyah : _toAyah,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: InputDecoration(labelText: t.ayahNumber),
          ),
        ),
      ],
    );
  }

  void _join() {
    final code = _code.text;
    if (GroupSubacRoomsClient.normalizeCode(code).isEmpty) return;
    _enter(
      (name) => _rooms.join(code, name),
      (room, _) => GroupSubacController.join(room),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = GroupSubacStrings.of(context);
    final surahs = context.read<QuranMetadataRepository>().getSurahs();
    return Scaffold(
      appBar: AppBar(title: Text(t.title)),
      body: SheetBody(
        child: AbsorbPointer(
          absorbing: _busy,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(t.intro),
              const SizedBox(height: 16),
              TextField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(labelText: t.yourName),
              ),
              if (_busy) ...[
                const SizedBox(height: 16),
                const LinearProgressIndicator(),
              ],
              const SizedBox(height: 24),
              SectionHeader(t.startSection),
              if (surahs.isNotEmpty) ...[
                _end(t, surahs, start: true),
                const SizedBox(height: 12),
                _end(t, surahs, start: false),
                const SizedBox(height: 12),
              ],
              DropdownButtonFormField<int>(
                initialValue: _capacity,
                decoration: InputDecoration(labelText: t.howMany),
                items: [
                  for (var n = 2; n <= GroupSubacState.maxCapacity; n++)
                    DropdownMenuItem(value: n, child: Text(t.people(n))),
                ],
                onChanged: (v) => setState(() => _capacity = v ?? _capacity),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: surahs.isEmpty ? null : () => _create(surahs),
                child: Text(t.start),
              ),
              const SizedBox(height: 32),
              SectionHeader(t.joinSection),
              TextField(
                controller: _code,
                textCapitalization: TextCapitalization.characters,
                decoration: InputDecoration(labelText: t.code),
                onSubmitted: (_) => _join(),
              ),
              const SizedBox(height: 12),
              OutlinedButton(onPressed: _join, child: Text(t.join)),
            ],
          ),
        ),
      ),
    );
  }
}
