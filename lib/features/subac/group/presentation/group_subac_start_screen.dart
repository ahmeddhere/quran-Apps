import 'package:flutter/material.dart';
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
import 'group_subac_session_screen.dart';
import 'group_subac_strings.dart';

/// Where a group Subac begins: start one over a Surah, or join one by its
/// code. Either way the person gives the name the others will see.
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

  /// Al-Mulk: a common Subac, short enough for a first go.
  int _surah = 67;
  bool _busy = false;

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

  void _create(List<Surah> surahs) {
    final surah = surahs.firstWhere((s) => s.number == _surah);
    final ayahs = [
      for (var a = 1; a <= surah.ayahCount; a++) AyahPosition(surah.number, a),
    ];
    _enter(
      _rooms.create,
      (room, name) => GroupSubacController.host(room, name: name, ayahs: ayahs),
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
    final l10n = context.l10n;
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
              DropdownButtonFormField<int>(
                initialValue: _surah,
                isExpanded: true,
                decoration: InputDecoration(labelText: t.surah),
                items: [
                  for (final s in surahs)
                    DropdownMenuItem(
                      value: s.number,
                      child: Text('${s.number}. ${s.localizedName(l10n)}'),
                    ),
                ],
                onChanged: (v) => setState(() => _surah = v ?? _surah),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: surahs.isEmpty ? null : () => _create(surahs),
                child: Text(t.create),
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
