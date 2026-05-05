import 'package:flutter/material.dart';

import '../../config/app_theme.dart';
import 'app_text_field.dart';

class AppTopBar extends StatelessWidget {
  const AppTopBar({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 64,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: AppTheme.slate200)),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final showMeta = constraints.maxWidth >= 620;

          return Row(
            children: [
              const Expanded(
                child: AppTextField.search(
                  hintText: 'Search orders, receipts...',
                ),
              ),
              if (showMeta) ...[
                const SizedBox(width: 24),
                const Icon(
                  Icons.calendar_today,
                  size: 18,
                  color: AppTheme.slate500,
                ),
                const SizedBox(width: 8),
                const Text(
                  'Current Date & Time',
                  style: TextStyle(
                    color: AppTheme.slate500,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              const SizedBox(width: 16),
              _TopIconButton(icon: Icons.help_outline, onPressed: () {}),
              const SizedBox(width: 4),
              Stack(
                clipBehavior: Clip.none,
                children: [
                  _TopIconButton(
                    icon: Icons.notifications_none,
                    onPressed: () {},
                  ),
                  Positioned(
                    right: 8,
                    top: 8,
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        color: AppTheme.danger,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

class _TopIconButton extends StatelessWidget {
  const _TopIconButton({required this.icon, required this.onPressed});

  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: onPressed,
      icon: Icon(icon),
      color: AppTheme.slate500,
      hoverColor: const Color(0xFFF1F5F9),
      tooltip: '',
    );
  }
}
