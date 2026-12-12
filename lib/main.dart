import 'package:flutter/material.dart';
import 'screens/home_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const PadmaPawukonApp());
}

class PadmaPawukonApp extends StatelessWidget {
  const PadmaPawukonApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'PADMA PAWUKON',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFF8B2635),
        brightness: Brightness.light,
      ),
      scaffoldBackgroundColor: const Color(0xFFFAF5EA),
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xFF321C24),
        foregroundColor: Color(0xFFF1D99F),
      ),
    ),
    home: const HomeScreen(),
  );
}
