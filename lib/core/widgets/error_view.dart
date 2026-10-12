import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';

import '../../l10n/l10n.dart';
import 'empty_state.dart';

/// The app's one "this didn't load" body: the [EmptyState] layout with the
/// glyph in the error colour and, when the failure can be retried, a Retry
/// button beneath — so a failure looks the same wherever it happens, and
/// always offers a way forward when there is one.
class ErrorView extends StatelessWidget {
  final String title;
  final String? message;
  final VoidCallback? onRetry;
  final IconData icon;

  const ErrorView({
    super.key,
    required this.title,
    this.message,
    this.onRetry,
    this.icon = FlutterRemix.error_warning_line,
  });

  @override
  Widget build(BuildContext context) {
    return EmptyState(
      icon: icon,
      title: title,
      subtitle: message,
      iconColor: Theme.of(context).colorScheme.error,
      action: onRetry == null
          ? null
          : OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(FlutterRemix.refresh_line),
              label: Text(context.l10n.commonRetry),
            ),
    );
  }
}
