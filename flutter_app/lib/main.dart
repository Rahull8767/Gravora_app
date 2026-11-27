import 'package:flutter/material.dart';
import 'core/theme/gravora_theme.dart';
import 'screens/main_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const GravoraApp());
}

class GravoraApp extends StatelessWidget {
  const GravoraApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'GRAVORA MODEL GENERATOR',
      debugShowCheckedModeBanner: false,
      theme: GravoraTheme.theme,
      home: const MainScreen(),
    );
  }
}
