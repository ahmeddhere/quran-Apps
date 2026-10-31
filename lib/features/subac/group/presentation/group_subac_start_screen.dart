import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/widgets/sheet_body.dart';
import '../../../../l10n/l10n.dart';
import '../../../audio/domain/ayah_position.dart';
import '../../../quran/domain/quran_metadata_repository.dart';
import '../../../quran/domain/surah.dart';
import '../../../quran/presentation/quran_labels.dart';
import '../../domain/subac_range_resolver.dart';
import '../group_subac_controller.dart';
import '../group_subac_room.dart';
import '../group_subac_rooms_client.dart';
import 'group_subac_session_screen.dart';
import 'group_subac_strings.dart';

/// Whole Juz' or whole Surahs: what a group Subac is picked by.
enum _RangeBy { juz, surah }

/// Where a group Subac begins, once Subac AI has been asked for more than
/// one person (see `SubacPeopleSheet`): the name the others will see, then
/// either the range — whole Juz' by default, or whole Surahs, from one to
/// another — for a room of [people], or the code of a room to join. The
/// room opens on its lobby, where the host starts once everyone is in.
class GroupSubacStartScreen extends StatefulWidget {
  /// Null: the real server.
  final GroupSubacRoomsClient? rooms;

  /// How many the room is for; null to join one by code instead.
  final int? people;

  /// The Juz' the range starts out at — where the reader is.
  final int juz;

  /// A room for [people].
  const GroupSubacStartScreen.create({
    super.key,
    this.rooms,
    required int this.people,
    this.juz = 30,
  });

  /// A room joined by its code.
  const GroupSubacStartScreen.join({super.key, this.rooms})
    : people = null,
      juz = 30;

  @override
  State<GroupSubacStartScreen> createState() => _GroupSubacStartScreenState();
}

class _GroupSubacStartScreenState extends State<GroupSubacStartScreen> {
  late final GroupSubacRoomsClient _rooms =
      widget.rooms ?? GroupSubacRoomsClient();
  final _name = TextEditingController();
  final _code = TextEditingController();

  _RangeBy _by = _RangeBy.juz;
  late int _fromJuz = widget.juz;
  late int _toJuz = widget.juz;
  int _fromSurah = 67;
  int _toSurah = 67;
  bool _busy = false;

  /// What the wait is for while [_busy]: the server, then the call.
  String? _status;

  @override
  void initState() {
    super.initState();
    unawaited(_rooms.warmUp());
  }

  @override
  void dispose() {
    if (widget.rooms == null) _rooms.close();
    _name.dispose();
    _code.dispose();
    super.dispose();
  }

  void _say(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  /// The name, or null (and a message) when there is none.
  String? _nameOrSay() {
    final name = _name.text.trim();
    if (name.isEmpty) _say(GroupSubacStrings.of(context).nameNeeded);
    return name.isEmpty ? null : name;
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
    setState(() {
      _busy = true;
      _status = widget.people != null ? t.creating : t.joining;
    });
    try {
      final ticket = await open(name);
      if (mounted) setState(() => _status = t.connecting);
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

  /// Every ayah from the start of the "from" Juz' or Surah to the end of
  /// the "to" one, picked either way round.
  List<AyahPosition> _range(QuranMetadataRepository metadata) {
    final surahs = metadata.getSurahs();
    final AyahPosition start;
    final AyahPosition end;
    switch (_by) {
      case _RangeBy.juz:
        final first = _fromJuz <= _toJuz ? _fromJuz : _toJuz;
        final last = _fromJuz <= _toJuz ? _toJuz : _fromJuz;
        final juz = metadata.getJuzList().firstWhere((j) => j.number == first);
        start = AyahPosition(juz.startSurahId, juz.startAyahNumber);
        end = SubacRangeResolver(metadata).juzEndPosition(last)!;
      case _RangeBy.surah:
        final first = _fromSurah <= _toSurah ? _fromSurah : _toSurah;
        final last = _fromSurah <= _toSurah ? _toSurah : _fromSurah;
        start = AyahPosition(first, 1);
        end = AyahPosition(
          last,
          surahs.firstWhere((s) => s.number == last).ayahCount,
        );
    }
    int countOf(int surah) =>
        surahs.firstWhere((s) => s.number == surah).ayahCount;
    return [
      for (var n = start.surah; n <= end.surah; n++)
        for (
          var a = n == start.surah ? start.ayah : 1;
          a <= (n == end.surah ? end.ayah : countOf(n));
          a++
        )
          AyahPosition(n, a),
    ];
  }

  void _create() {
    if (_nameOrSay() == null) return;
    final ayahs = _range(context.read<QuranMetadataRepository>());
    final capacity = widget.people!;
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

  void _join() {
    if (_nameOrSay() == null) return;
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
    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        appBar: AppBar(title: Text(t.title)),
        body: SheetBody(
          child: AbsorbPointer(
            absorbing: _busy,
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                if (_busy) ...[
                  const LinearProgressIndicator(),
                  if (_status != null) ...[
                    const SizedBox(height: 8),
                    Text(_status!, textAlign: TextAlign.center),
                  ],
                  const SizedBox(height: 24),
                ],
                TextField(
                  controller: _name,
                  textCapitalization: TextCapitalization.words,
                  decoration: InputDecoration(labelText: t.yourName),
                ),
                const SizedBox(height: 24),
                ...widget.people == null ? _joinStep(t) : _createStep(t),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _createStep(GroupSubacStrings t) {
    final metadata = context.read<QuranMetadataRepository>();
    final l10n = context.l10n;
    final juzList = metadata.getJuzList();
    final surahs = metadata.getSurahs();

    Widget picker(int value, ValueChanged<int> onChanged, String label) =>
        DropdownButtonFormField<int>(
          key: ValueKey('$_by$label'),
          initialValue: value,
          isExpanded: true,
          menuMaxHeight: 320,
          decoration: InputDecoration(labelText: label),
          items: switch (_by) {
            _RangeBy.juz => [
              for (final j in juzList)
                DropdownMenuItem(
                  value: j.number,
                  child: Text(l10n.commonJuzPlain(j.number)),
                ),
            ],
            _RangeBy.surah => [
              for (final Surah s in surahs)
                DropdownMenuItem(
                  value: s.number,
                  child: Text(
                    '${s.number}. ${s.localizedName(l10n)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
          },
          onChanged: (v) {
            if (v != null) setState(() => onChanged(v));
          },
        );

    final byJuz = _by == _RangeBy.juz;
    return [
      SegmentedButton<_RangeBy>(
        segments: [
          ButtonSegment(value: _RangeBy.juz, label: Text(t.byJuz)),
          ButtonSegment(value: _RangeBy.surah, label: Text(t.bySurah)),
        ],
        selected: {_by},
        onSelectionChanged: (s) => setState(() => _by = s.first),
      ),
      const SizedBox(height: 20),
      Row(
        children: [
          Expanded(
            child: picker(
              byJuz ? _fromJuz : _fromSurah,
              (v) => byJuz ? _fromJuz = v : _fromSurah = v,
              t.from,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: picker(
              byJuz ? _toJuz : _toSurah,
              (v) => byJuz ? _toJuz = v : _toSurah = v,
              t.to,
            ),
          ),
        ],
      ),
      const SizedBox(height: 12),
      Text(t.people(widget.people!), textAlign: TextAlign.center),
      const SizedBox(height: 24),
      FilledButton(
        onPressed: juzList.isEmpty || surahs.isEmpty ? null : _create,
        child: Text(t.createRoom),
      ),
    ];
  }

  List<Widget> _joinStep(GroupSubacStrings t) => [
    TextField(
      controller: _code,
      textAlign: TextAlign.center,
      textCapitalization: TextCapitalization.characters,
      style: Theme.of(context).textTheme.headlineSmall,
      decoration: InputDecoration(labelText: t.code),
      onSubmitted: (_) => _join(),
    ),
    const SizedBox(height: 24),
    FilledButton(onPressed: _join, child: Text(t.join)),
  ];
}
