import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/diary_provider.dart';
import 'diary_home_screen.dart';
import 'pin_lock_screen.dart';

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final diaryProvider = Provider.of<DiaryProvider>(context);
    diaryProvider.checkAutoLock();

    return diaryProvider.isLocked
        ? const PinLockScreen()
        : const DiaryHomeScreen();
  }
}
