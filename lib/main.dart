import 'dart:convert';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'firebase_options.dart';
import 'models/diary_entry.dart';
import 'providers/diary_provider.dart';
import 'screens/auth_gate.dart';
import 'services/notification_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  await NotificationService.init();

  final prefs = await SharedPreferences.getInstance();
  final pin = prefs.getString(DiaryProvider.pinKey);
  final themeIndex = prefs.getInt(DiaryProvider.themeKey);
  final themeMode = themeIndex != null
      ? ThemeMode.values[themeIndex]
      : ThemeMode.system;
  final colorValue = prefs.getInt(DiaryProvider.colorKey);
  final seedColor = colorValue != null ? Color(colorValue) : Colors.deepPurple;
  final fontSize = prefs.getDouble(DiaryProvider.fontSizeKey) ?? 18.0;
  final String? entriesJson = prefs.getString(DiaryProvider.storageKey);
  final List<DiaryEntry> entries = (entriesJson != null)
      ? (json.decode(entriesJson) as List<dynamic>)
            .map((item) => DiaryEntry.fromMap(item))
            .toList()
      : [];

  runApp(
    ChangeNotifierProvider(
      // Pasar los valores iniciales al constructor del Provider
      create: (context) => DiaryProvider(
        prefs: prefs,
        initialEntries: entries,
        initialPin: pin,
        initialThemeMode: themeMode,
        initialSeedColor: seedColor,
        initialFontSize: fontSize,
      ),
      child: const MyApp(),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    final diaryProvider = Provider.of<DiaryProvider>(context);
    final colorScheme = ColorScheme.fromSeed(
      seedColor: diaryProvider.seedColor,
      brightness: Brightness.light,
    );

    final darkColorScheme = ColorScheme.fromSeed(
      seedColor: diaryProvider.seedColor,
      brightness: Brightness.dark,
    );

    return MaterialApp(
      title: 'Mi Diario Mágico',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: colorScheme,
        textTheme: GoogleFonts.openSansTextTheme(),
        appBarTheme: AppBarTheme(
          centerTitle: true,
          titleTextStyle: GoogleFonts.oswald(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: colorScheme.onSurface,
          ),
        ),
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorScheme: darkColorScheme,
        textTheme: GoogleFonts.openSansTextTheme(ThemeData.dark().textTheme),
        appBarTheme: AppBarTheme(
          centerTitle: true,
          titleTextStyle: GoogleFonts.oswald(
            fontSize: 24,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      themeMode: diaryProvider.themeMode,
      home: const AuthGate(),
    );
  }
}