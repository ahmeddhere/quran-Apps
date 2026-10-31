import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/widgets/section_header.dart';
import '../../../../core/widgets/sheet_body.dart';
import '../../../../core/widgets/status_pill.dart';
import '../../../../l10n/l10n.dart';
import '../../../audio/domain/ayah_position.dart';
import '../../../quran/domain/quran_metadata_repository.dart';
import '../../../quran/presentation/quran_labels.dart';
import '../../../quran/presentation/quran_reader_screen.dart';
import '../../domain/subac_recall.dart';
import '../group_subac_controller.dart';
import '../group_subac_room.dart';
import '../group_subac_state.dart';
import 'group_subac_strings.dart';
import 'group_subac_turn_banner.dart';

/// A group Subac from the lobby to the end: the code to share and who is
/// in, then whose turn it is, then how it went. Once the host starts, the
/// Mushaf opens over it (see `QuranReaderScreen.groupSubac`), where the
/// turns are taken; backing out of the Mushaf lands here, still in the
/// session.
///
/// Owns [controller] (and through it the room): leaving this screen leaves
/// the session. The microphone opens on this phone's turn and closes after
/// it, so only the reciter is heard; the app-bar button overrides that
/// until the next turn.
class GroupSubacSessionScreen extends StatefulWidget {
  final GroupSubacController controller;
  final GroupSubacMic mic;

  /// The session's code, to share.
  final String code;

  /// Whether the Mushaf opens by itself once the session starts. Off only
  /// where there is no reader to open (tests).
  final bool opensMushaf;

  const GroupSubacSessionScreen({
    super.key,
    required this.controller,
    required this.mic,
    required this.code,
    this.opensMushaf = true,
  });

  @override
  State<GroupSubacSessionScreen> createState() =>
      _GroupSubacSessionScreenState();
}

class _GroupSubacSessionScreenState extends State<GroupSubacSessionScreen> {
  GroupSubacController get _session => widget.controller;

  /// The turn the microphone was last set for, so it is set once per turn
  /// and a manual change holds until the next one.
  String? _micTurn;

  /// Whether the Mushaf has been opened for this session, so it opens by
  /// itself only once.
  bool _openedMushaf = false;

  /// Set once the Mushaf was left with ✕ or Close: this screen goes too,
  /// without asking again.
  bool _leaving = false;

  @override
  void initState() {
    super.initState();
    _session.addListener(_onChanged);
  }

  @override
  void dispose() {
    _session.removeListener(_onChanged);
    _session.dispose();
    super.dispose();
  }

  void _onChanged() {
    final s = _session.state;
    final turn = s == null || !_session.isActive
        ? null
        : '${s.index}:${s.turnOf}';
    if (turn != _micTurn) {
      _micTurn = turn;
      unawaited(_setMic(_session.isMyTurn));
      if (_session.isMyTurn) unawaited(HapticFeedback.mediumImpact());
    }
    if (widget.opensMushaf && _session.isActive && !_openedMushaf) {
      _openedMushaf = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_openMushaf());
      });
    }
    if (mounted) setState(() {});
  }

  /// The Mushaf at the current ayah's page, following the session.
  Future<void> _openMushaf() async {
    final ayah = _session.currentAyah ?? _session.state?.ayahs.firstOrNull;
    if (ayah == null) return;
    final page = context.read<QuranMetadataRepository>().pageForAyah(
      ayah.surah,
      ayah.ayah,
    );
    final leave = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) =>
            QuranReaderScreen(initialPage: page, groupSubac: _session),
      ),
    );
    if (leave != true || !mounted) return;
    setState(() => _leaving = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).pop();
    });
  }

  Future<void> _setMic(bool on) async {
    await widget.mic.setMicrophone(on: on);
    if (mounted) setState(() {});
  }

  Future<bool> _confirmLeave() async {
    final t = GroupSubacStrings.of(context);
    final leave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(t.leaveTitle),
        content: Text(t.leaveBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(t.stay),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(t.leave),
          ),
        ],
      ),
    );
    return leave ?? false;
  }

  String _ayahText(AyahPosition a) {
    final l10n = context.l10n;
    final surahs = context.read<QuranMetadataRepository>().getSurahs();
    final surah = surahs.where((s) => s.number == a.surah).firstOrNull;
    final name = surah?.localizedName(l10n) ?? '${a.surah}';
    return GroupSubacStrings.of(context).ayah(name, a.ayah);
  }

  @override
  Widget build(BuildContext context) {
    final t = GroupSubacStrings.of(context);
    final finished = _session.phase == GroupSubacPhase.completed;
    final micOn = widget.mic.isMicrophoneEnabled;
    return PopScope(
      canPop: finished || _leaving,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final navigator = Navigator.of(context);
        if (await _confirmLeave()) navigator.pop();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(t.title),
          actions: [
            if (!finished)
              IconButton(
                tooltip: micOn ? t.micOn : t.micOff,
                icon: Icon(micOn ? Icons.mic : Icons.mic_off),
                onPressed: () => unawaited(_setMic(!micOn)),
              ),
          ],
        ),
        body: SheetBody(
          child: switch (_session.phase) {
            null => _Waiting(text: t.joining),
            GroupSubacPhase.lobby => _lobby(t),
            GroupSubacPhase.reciting => _reciting(t),
            GroupSubacPhase.completed => _completed(t),
          },
        ),
      ),
    );
  }

  Widget _lobby(GroupSubacStrings t) {
    final s = _session.state!;
    final enough = s.members.length >= 2;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _CodeCard(code: widget.code),
        const SizedBox(height: 16),
        SectionHeader(t.members(s.members.length, s.capacity)),
        _MemberList(state: s, selfId: _session.selfId),
        const SizedBox(height: 24),
        if (_session.isHost) ...[
          FilledButton(
            onPressed: enough ? _session.start : null,
            child: Text(t.start),
          ),
          if (!enough) ...[
            const SizedBox(height: 8),
            Text(t.needTwo, textAlign: TextAlign.center),
          ],
        ] else
          Text(t.waitingForHost, textAlign: TextAlign.center),
      ],
    );
  }

  Widget _reciting(GroupSubacStrings t) {
    final s = _session.state!;
    final mine = _session.isMyTurn;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        GroupSubacTurnBanner(
          turn: mine ? t.yourTurn : t.turnOf(_session.turnMember?.name ?? ''),
          ayah: _ayahText(s.currentAyah!),
          isMine: mine,
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          icon: const Icon(Icons.menu_book),
          label: Text(t.openMushaf),
          onPressed: () => unawaited(_openMushaf()),
        ),
        // Away from the Mushaf, where the ear listens, the reciter says
        // when they are done.
        if (mine) ...[
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: () => _session.finishMyTurn(null),
            child: Text(t.done),
          ),
        ],
        if (_session.isHost && !mine)
          OutlinedButton(onPressed: _session.skip, child: Text(t.skip)),
        const SizedBox(height: 16),
        SectionHeader(t.members(s.members.length, s.capacity)),
        _MemberList(state: s, selfId: _session.selfId),
      ],
    );
  }

  Widget _completed(GroupSubacStrings t) {
    final grades = _session.state!.grades.values;
    int count(SubacRecallGrade g) => grades.where((x) => x == g).length;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(t.finished, style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 8),
        if (grades.isNotEmpty)
          Text(
            t.summary(
              count(SubacRecallGrade.good),
              count(SubacRecallGrade.fixed),
              count(SubacRecallGrade.hinted),
            ),
          ),
        const SizedBox(height: 24),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(t.close),
        ),
      ],
    );
  }
}

class _Waiting extends StatelessWidget {
  final String text;

  const _Waiting({required this.text});

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const CircularProgressIndicator(),
        const SizedBox(height: 16),
        Text(text),
      ],
    ),
  );
}

/// The session's code, large enough to read out, with copy and share.
class _CodeCard extends StatelessWidget {
  final String code;

  const _CodeCard({required this.code});

  @override
  Widget build(BuildContext context) {
    final t = GroupSubacStrings.of(context);
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Text(t.shareCode, textAlign: TextAlign.center),
            const SizedBox(height: 8),
            SelectableText(
              code,
              style: theme.textTheme.displaySmall?.copyWith(letterSpacing: 6),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                TextButton.icon(
                  icon: const Icon(Icons.copy),
                  label: Text(t.copy),
                  onPressed: () async {
                    final messenger = ScaffoldMessenger.of(context);
                    await Clipboard.setData(ClipboardData(text: code));
                    messenger
                      ..hideCurrentSnackBar()
                      ..showSnackBar(SnackBar(content: Text(t.copied)));
                  },
                ),
                TextButton.icon(
                  icon: const Icon(Icons.share),
                  label: Text(t.share),
                  onPressed: () => unawaited(
                    SharePlus.instance.share(
                      ShareParams(text: t.shareText(code)),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Everyone in the rotation, in turn order: the host marked, this phone
/// marked, the reciter highlighted.
class _MemberList extends StatelessWidget {
  final GroupSubacState state;
  final String selfId;

  const _MemberList({required this.state, required this.selfId});

  @override
  Widget build(BuildContext context) {
    final t = GroupSubacStrings.of(context);
    return Column(
      children: [
        for (final m in state.members)
          ListTile(
            selected: m.id == state.turnOf,
            leading: Icon(
              m.id == state.turnOf ? Icons.record_voice_over : Icons.person,
            ),
            title: Text(m.id == selfId ? '${m.name} (${t.you})' : m.name),
            trailing: m.id == state.hostId
                ? StatusPill(label: t.host, tone: StatusTone.accent)
                : null,
          ),
      ],
    );
  }
}
