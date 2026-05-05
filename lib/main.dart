import 'package:flutter/material.dart';

import 'config/app_theme.dart';
import 'core/widgets/app_shell.dart';

void main() {
  runApp(const NoveStoreManagementApp());
}

class NoveStoreManagementApp extends StatelessWidget {
  const NoveStoreManagementApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Nove Store Management',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: const AppShell(),
    );
  }
}
