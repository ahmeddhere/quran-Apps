import 'package:flutter/foundation.dart';

import '../../settings/data/app_settings.dart';
import '../data/notification_permission.dart';

/// Tracks the first-launch permission step. The earlier steps need no state of
/// their own: the download decides itself from what is on disk, and the
/// language step is done once `LocaleProvider.language` is non-null.
class OnboardingController extends ChangeNotifier {
  final AppSettings _settings;
  final NotificationPermission permission;

  OnboardingController(this._settings, this.permission)
    : _permissionsDone =
          _settings.getPermissionsOnboarded() || !permission.isRelevant;

  bool _permissionsDone;

  /// True once the permission step has been answered — or has nothing to ask
  /// on this platform.
  bool get permissionsDone => _permissionsDone;

  /// Records the step as finished (whatever the answer was) and never shows it
  /// again.
  Future<void> completePermissions() async {
    if (_permissionsDone) return;
    _permissionsDone = true;
    notifyListeners();
    await _settings.setPermissionsOnboarded();
  }
}
