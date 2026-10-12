import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/accent_tile.dart';
import '../../../l10n/l10n.dart';
import 'onboarding_controller.dart';
import 'onboarding_scaffold.dart';

/// First-launch step 3: explain, then ask for notifications — the only
/// permission needed up front. Granted, denied or skipped, the reader moves on
/// (a denial just says where to change it later); a device that already
/// allows notifications never sees this screen.
class PermissionsStepScreen extends StatefulWidget {
  const PermissionsStepScreen({super.key});

  @override
  State<PermissionsStepScreen> createState() => _PermissionsStepScreenState();
}

class _PermissionsStepScreenState extends State<PermissionsStepScreen> {
  bool _checking = true;
  bool _denied = false;
  bool _requesting = false;

  @override
  void initState() {
    super.initState();
    _skipIfAlreadyGranted();
  }

  Future<void> _skipIfAlreadyGranted() async {
    final controller = context.read<OnboardingController>();
    if (await controller.permission.isGranted()) {
      await controller.completePermissions();
      return;
    }
    if (mounted) setState(() => _checking = false);
  }

  Future<void> _allow() async {
    final controller = context.read<OnboardingController>();
    setState(() => _requesting = true);
    final granted = await controller.permission.request();
    if (!mounted) return;
    if (granted) {
      await controller.completePermissions();
    } else {
      setState(() {
        _requesting = false;
        _denied = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    // Frame only, for the instant the system is asked whether it is needed.
    if (_checking) return const Scaffold();

    final l10n = context.l10n;
    final theme = Theme.of(context);
    final controller = context.read<OnboardingController>();
    final duration = AppMotion.duration(context, AppMotion.standard);

    return OnboardingScaffold(
      icon: FlutterRemix.notification_3_line,
      title: l10n.onboardingNotificationsTitle,
      body: AnimatedSwitcher(
        duration: duration,
        child: Row(
          key: ValueKey(_denied),
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AccentTile(
              child: Icon(
                _denied
                    ? FlutterRemix.notification_off_line
                    : FlutterRemix.notification_3_line,
                size: 20,
                color: theme.colorScheme.onSurface,
              ),
            ),
            const SizedBox(width: AppSpacing.lg),
            Expanded(
              child: Text(
                _denied
                    ? l10n.onboardingNotificationsDenied
                    : l10n.onboardingNotificationsBody,
                style: theme.textTheme.bodyLarge?.copyWith(height: 1.5),
              ),
            ),
          ],
        ),
      ),
      footer: _denied
          ? FilledButton(
              key: const ValueKey('permissions-continue'),
              onPressed: controller.completePermissions,
              child: Text(l10n.onboardingContinue),
            )
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FilledButton(
                  key: const ValueKey('permissions-allow'),
                  onPressed: _requesting ? null : _allow,
                  child: Text(l10n.onboardingAllow),
                ),
                const SizedBox(height: AppSpacing.sm),
                TextButton(
                  key: const ValueKey('permissions-skip'),
                  onPressed: _requesting
                      ? null
                      : controller.completePermissions,
                  child: Text(l10n.onboardingNotNow),
                ),
              ],
            ),
    );
  }
}
