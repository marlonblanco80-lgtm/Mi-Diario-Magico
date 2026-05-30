import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/diary_provider.dart';
import 'auth_screen.dart';
import 'diary_home_screen.dart';
import 'pin_lock_screen.dart';

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  StreamSubscription<User?>? _authSubscription;

  @override
  void initState() {
    super.initState();
    _authSubscription =
        FirebaseAuth.instance.authStateChanges().listen((user) async {
      if (user != null && mounted) {
        await context.read<DiaryProvider>().loadFromCloud();
      }
    });
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final diaryProvider = Provider.of<DiaryProvider>(context);
    diaryProvider.checkAutoLock();

    if (!diaryProvider.authService.isSignedIn) {
      return const AuthScreen();
    }

    return diaryProvider.isLocked
        ? const PinLockScreen()
        : const DiaryHomeScreen();
  }
}
