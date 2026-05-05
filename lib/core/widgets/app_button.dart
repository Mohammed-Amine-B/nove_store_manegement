import 'package:flutter/material.dart';

import '../../config/app_theme.dart';

enum AppButtonTone { primary, secondary, danger }

class AppButton extends StatelessWidget {
  const AppButton({
    required this.label,
    required this.onPressed,
    this.icon,
    this.tone = AppButtonTone.primary,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final AppButtonTone tone;

  @override
  Widget build(BuildContext context) {
    final background = switch (tone) {
      AppButtonTone.primary => AppTheme.primary,
      AppButtonTone.secondary => Colors.white,
      AppButtonTone.danger => AppTheme.danger,
    };
    final foreground = switch (tone) {
      AppButtonTone.secondary => AppTheme.slate700,
      _ => Colors.white,
    };
    final border = switch (tone) {
      AppButtonTone.secondary => AppTheme.slate200,
      _ => Colors.transparent,
    };

    return FilledButton.icon(
      onPressed: onPressed,
      icon: icon == null ? const SizedBox.shrink() : Icon(icon, size: 18),
      label: Text(label),
      style: FilledButton.styleFrom(
        backgroundColor: background,
        foregroundColor: foreground,
        disabledBackgroundColor: AppTheme.slate200,
        disabledForegroundColor: AppTheme.slate500,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: border),
        ),
        elevation: tone == AppButtonTone.primary ? 2 : 0,
      ),
    );
  }
}
