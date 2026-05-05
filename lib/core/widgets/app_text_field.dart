import 'package:flutter/material.dart';

import '../../config/app_theme.dart';

class AppTextField extends StatelessWidget {
  const AppTextField({
    required this.hintText,
    this.prefixIcon,
    this.controller,
    this.onChanged,
    super.key,
  });

  const AppTextField.search({
    required this.hintText,
    this.controller,
    this.onChanged,
    super.key,
  }) : prefixIcon = Icons.search;

  final String hintText;
  final IconData? prefixIcon;
  final TextEditingController? controller;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      onChanged: onChanged,
      decoration: InputDecoration(
        hintText: hintText,
        hintStyle: const TextStyle(color: AppTheme.slate500, fontSize: 14),
        prefixIcon: prefixIcon == null
            ? null
            : Icon(prefixIcon, color: AppTheme.slate500, size: 20),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 13,
        ),
      ),
    );
  }
}

class AppDropdown extends StatelessWidget {
  const AppDropdown({
    required this.value,
    required this.items,
    this.onChanged,
    super.key,
  });

  final String value;
  final List<String> items;
  final ValueChanged<String?>? onChanged;

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<String>(
      initialValue: value,
      isExpanded: true,
      items: items
          .map((item) => DropdownMenuItem(value: item, child: Text(item)))
          .toList(),
      onChanged: onChanged,
      decoration: const InputDecoration(
        fillColor: Colors.white,
        contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      ),
      style: const TextStyle(color: AppTheme.slate700, fontSize: 14),
    );
  }
}
