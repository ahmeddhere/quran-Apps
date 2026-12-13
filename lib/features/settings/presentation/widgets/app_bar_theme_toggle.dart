import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../quran/presentation/widgets/reader_top_bar.dart';
import '../theme_provider.dart';

/// The Mushaf top bar's light/dark switch as an action for the other reading
/// screens' bars (`GlassAppBar`), drawn in the bar's own icon colour.
class AppBarThemeToggle extends StatelessWidget {
  const AppBarThemeToggle({super.key});

  @override
  Widget build(BuildContext context) {
    return ThemeToggle(
      color: IconTheme.of(context).color,
      onToggle: () =>
          unawaited(context.read<ThemeProvider>().toggleDarkMode(context)),
    );
  }
}
