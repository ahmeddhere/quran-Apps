import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';
import 'package:quran_app/features/settings/data/app_settings.dart';

/// The extra providers `QuranReaderScreen` needs beyond what a given test's own
/// tree supplies. Today that is just [AppSettings] (the reader reads it for
/// Subac's range defaults). Kept as a helper so the many reader tests that
/// spread it do not each have to know exactly which providers the screen
/// depends on.
///
/// Named for the since-removed Memorization Mode; the name is only kept to
/// avoid touching every call site and can be renamed in a follow-up.
List<SingleChildWidget> readerScreenProviders(AppSettings appSettings) => [
  Provider<AppSettings>.value(value: appSettings),
];
