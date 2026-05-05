import 'package:flutter/material.dart';

class AppStatusBadge extends StatelessWidget {
  const AppStatusBadge({
    required this.label,
    required this.backgroundColor,
    required this.foregroundColor,
    super.key,
  });

  const AppStatusBadge.active({super.key})
    : label = 'Active',
      backgroundColor = const Color(0xFFD1FAE5),
      foregroundColor = const Color(0xFF047857);

  const AppStatusBadge.cancelled({super.key})
    : label = 'Cancelled',
      backgroundColor = const Color(0xFFE2E8F0),
      foregroundColor = const Color(0xFF475569);

  final String label;
  final Color backgroundColor;
  final Color foregroundColor;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        child: Text(
          label.toUpperCase(),
          style: TextStyle(
            color: foregroundColor,
            fontSize: 11,
            fontWeight: FontWeight.w800,
            letterSpacing: .4,
          ),
        ),
      ),
    );
  }
}
