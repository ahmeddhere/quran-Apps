import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// A search field set directly in the navy app bar — white text, a muted
/// white hint and cursor, no fill or border — so a search screen's bar reads
/// as the same frame as every other screen's, with the query written into it.
class FrameSearchField extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode? focusNode;
  final String hintText;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  const FrameSearchField({
    super.key,
    required this.controller,
    required this.hintText,
    this.focusNode,
    this.onChanged,
    this.onSubmitted,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final frame = AppColors.of(context);
    return TextField(
      controller: controller,
      focusNode: focusNode,
      autofocus: true,
      textInputAction: TextInputAction.search,
      style: theme.textTheme.bodyLarge?.copyWith(color: frame.onFrame),
      cursorColor: frame.onFrame,
      decoration: InputDecoration(
        hintText: hintText,
        hintStyle: theme.textTheme.bodyLarge?.copyWith(
          color: frame.onFrameMuted,
        ),
        filled: false,
        border: InputBorder.none,
        enabledBorder: InputBorder.none,
        focusedBorder: InputBorder.none,
        isCollapsed: true,
      ),
      onChanged: onChanged,
      onSubmitted: onSubmitted,
    );
  }
}
