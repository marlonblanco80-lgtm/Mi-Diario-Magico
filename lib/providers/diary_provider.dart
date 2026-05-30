import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:local_auth/local_auth.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/diary_entry.dart';
import '../services/auth_service.dart';
import '../services/firestore_service.dart';

enum SortMode { newest, oldest, alphabetical, favoritesFirst }

class DiaryProvider with ChangeNotifier {
  final SharedPreferences _prefs;
  final List<DiaryEntry> _entries;
  String? _pin;
  bool _isAppUnlocked = false;
  int _failedAttempts = 0;
  DateTime? _lockedUntil;
  String _searchQuery = '';
  ThemeMode _themeMode;
  Color _seedColor;
  double _fontSize;
  bool _showOnlyFavorites = false;
  bool _showDrafts = false;
  String? _emojiFilter;
  final Set<String> _unlockedAchievements = {};
  SortMode _sortMode = SortMode.newest;
  DateTime _lastActivity = DateTime.now();
  int _currentStreak = 0;
  DateTime? _lastEntryDate;
  int _xp = 0;

  static const storageKey = 'diary_entries';
  static const pinKey = 'diary_pin';
  static const themeKey = 'diary_theme';
  static const colorKey = 'diary_color';
  static const fontSizeKey = 'diary_font_size';
  static const _failedAttemptsKey = 'diary_pin_failed_attempts';
  static const _lockedUntilKey = 'diary_pin_locked_until';
  static const _sortModeKey = 'diary_sort_mode';
  static const _lastActivityKey = 'diary_last_activity';
  static const _streakKey = 'diary_streak';
  static const _lastEntryDateKey = 'diary_last_entry_date';
  static const _xpKey = 'diary_xp';
  static const _achievementsKey = 'diary_achievements';
  static const _autoLockMinutes = 5;

  final AuthService _authService = AuthService();
  final FirestoreService _firestoreService = FirestoreService();
  bool _syncing = false;

  AuthService get authService => _authService;
  bool get syncing => _syncing;

  DiaryProvider({
    required SharedPreferences prefs,
    List<DiaryEntry>? initialEntries,
    String? initialPin,
    ThemeMode? initialThemeMode,
    Color? initialSeedColor,
    double? initialFontSize,
  }) : _prefs = prefs,
       _entries = initialEntries ?? [],
       _pin = initialPin,
       _themeMode = initialThemeMode ?? ThemeMode.system,
       _seedColor = initialSeedColor ?? Colors.deepPurple,
       _fontSize = initialFontSize ?? 18.0,
       _failedAttempts = prefs.getInt(_failedAttemptsKey) ?? 0,
       _lockedUntil = prefs.getInt(_lockedUntilKey) != null
           ? DateTime.fromMillisecondsSinceEpoch(prefs.getInt(_lockedUntilKey)!)
           : null,
       _sortMode = SortMode.values[prefs.getInt(_sortModeKey) ?? 0],
       _lastActivity = DateTime.fromMillisecondsSinceEpoch(
         prefs.getInt(_lastActivityKey) ??
             DateTime.now().millisecondsSinceEpoch,
       ),
       _currentStreak = prefs.getInt(_streakKey) ?? 0,
        _xp = prefs.getInt(_xpKey) ?? 0,
       _lastEntryDate = prefs.getInt(_lastEntryDateKey) != null
           ? DateTime.fromMillisecondsSinceEpoch(
               prefs.getInt(_lastEntryDateKey)!,
             )
           : null {
    _unlockedAchievements.addAll(
      (prefs.getStringList(_achievementsKey) ?? [])
          .where((k) => achievements.containsKey(k)),
    );
  }

  List<DiaryEntry> get entries {
    Iterable<DiaryEntry> filtered = _entries;
    if (!_showDrafts) {
      filtered = filtered.where((e) => !e.isDraft);
    }
    if (_showOnlyFavorites) {
      filtered = filtered.where((e) => e.isFavorite);
    }
    if (_emojiFilter != null) {
      filtered = filtered.where((e) => e.emoji == _emojiFilter);
    }
    if (_searchQuery.isNotEmpty) {
      filtered = filtered.where(
        (e) =>
            e.title.toLowerCase().contains(_searchQuery.toLowerCase()) ||
            e.content.toLowerCase().contains(_searchQuery.toLowerCase()),
      );
    }
    List<DiaryEntry> result = filtered.toList();

    switch (_sortMode) {
      case SortMode.newest:
        result.sort((a, b) => b.date.compareTo(a.date));
        break;
      case SortMode.oldest:
        result.sort((a, b) => a.date.compareTo(b.date));
        break;
      case SortMode.alphabetical:
        result.sort(
          (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
        );
        break;
      case SortMode.favoritesFirst:
        result.sort((a, b) {
          if (a.isFavorite && !b.isFavorite) return -1;
          if (!a.isFavorite && b.isFavorite) return 1;
          return b.date.compareTo(a.date);
        });
        break;
    }
    return result;
  }

  void addEntry(
    String title,
    String content,
    String emoji, {
    DateTime? unlockDate,
    bool isDraft = false,
  }) {
    final newEntry = DiaryEntry(
      id: '${DateTime.now().millisecondsSinceEpoch}-${Random().nextInt(99999)}',
      title: title,
      content: content,
      date: DateTime.now(),
      emoji: emoji,
      unlockDate: unlockDate,
      isDraft: isDraft,
    );
    _entries.insert(0, newEntry);
    _updateStreak();
    _xp += 10;
    _prefs.setInt(_xpKey, _xp);
    _saveToPrefs();
    _syncToCloud();
    _checkAchievements();
    notifyListeners();
  }

  void toggleDraft(String id) {
    final index = _entries.indexWhere((e) => e.id == id);
    if (index != -1) {
      _entries[index] = _entries[index].copyWith(
        isDraft: !_entries[index].isDraft,
      );
      _saveToPrefs();
      notifyListeners();
    }
  }

  Future<void> _saveToPrefs() async {
    try {
      final String encoded = json.encode(_entries);
      await _prefs.setString(storageKey, encoded);
    } catch (e) {
      developer.log('Error guardando entradas: $e', name: 'app.diary');
    }
  }

  Future<void> _syncToCloud() async {
    if (!_authService.isSignedIn || _syncing) return;
    _syncing = true;
    try {
      for (final entry in _entries) {
        await _firestoreService.saveEntry(entry);
      }
    } catch (e) {
      developer.log('Error syncing to cloud: $e', name: 'app.diary');
    } finally {
      _syncing = false;
    }
  }

  Future<void> loadFromCloud() => _loadFromCloud();

  Future<void> _loadFromCloud() async {
    if (!_authService.isSignedIn) return;
    try {
      final cloudEntries = await _firestoreService.loadEntries();
      if (cloudEntries.isNotEmpty) {
        _entries.clear();
        _entries.addAll(cloudEntries);
      _saveToPrefs();
      _syncToCloud();
      notifyListeners();
      }
    } catch (e) {
      developer.log('Error loading from cloud: $e', name: 'app.diary');
    }
  }

  bool get isLocked => _pin != null && !_isAppUnlocked;
  bool get hasPin => _pin != null;
  int get pinLength => _pin?.length ?? 0;
  bool get isLockedOut =>
      _lockedUntil != null && DateTime.now().isBefore(_lockedUntil!);
  Duration? get lockTimeRemaining =>
      isLockedOut ? _lockedUntil!.difference(DateTime.now()) : null;
  String get searchQuery => _searchQuery;
  ThemeMode get themeMode => _themeMode;
  Color get seedColor => _seedColor;
  double get fontSize => _fontSize;
  bool get showOnlyFavorites => _showOnlyFavorites;
  bool get showDrafts => _showDrafts;
  String? get emojiFilter => _emojiFilter;
  Set<String> get unlockedAchievements => _unlockedAchievements;
  SortMode get sortMode => _sortMode;

  static const achievements = {
    'first_entry': {'emoji': '🌟', 'title': 'Primera entrada', 'desc': 'Escribe tu primera entrada', 'xp': 10},
    'streak_3': {'emoji': '🔥', 'title': 'Racha de 3 días', 'desc': 'Escribe 3 días seguidos', 'xp': 20},
    'streak_7': {'emoji': '💫', 'title': 'Racha de 7 días', 'desc': 'Escribe 7 días seguidos', 'xp': 50},
    'streak_30': {'emoji': '🏆', 'title': 'Racha de 30 días', 'desc': 'Escribe 30 días seguidos', 'xp': 200},
    'entries_10': {'emoji': '📝', 'title': '10 entradas', 'desc': 'Crea 10 entradas', 'xp': 30},
    'entries_50': {'emoji': '📚', 'title': '50 entradas', 'desc': 'Crea 50 entradas', 'xp': 100},
    'entries_100': {'emoji': '👑', 'title': '100 entradas', 'desc': 'Crea 100 entradas', 'xp': 300},
    'favorites_5': {'emoji': '❤️', 'title': '5 favoritos', 'desc': 'Marca 5 entradas como favoritas', 'xp': 25},
    'draft_first': {'emoji': '✏️', 'title': 'Borrador', 'desc': 'Guarda tu primer borrador', 'xp': 5},
    'time_capsule': {'emoji': '⏰', 'title': 'Cápsula del tiempo', 'desc': 'Crea una entrada con fecha futura', 'xp': 15},
  };
  int get currentStreak => _currentStreak;
  int get xp => _xp;
  int get level => (_xp / 50).floor() + 1;
  int get xpForNextLevel => 50 - (_xp % 50);

  void deleteEntry(String id) {
    _entries.removeWhere((entry) => entry.id == id);
    _saveToPrefs();
    _firestoreService.deleteEntry(id);
    notifyListeners();
  }

  void recordActivity() {
    _lastActivity = DateTime.now();
    _prefs.setInt(_lastActivityKey, _lastActivity.millisecondsSinceEpoch);
  }

  void setSearchQuery(String query) {
    _searchQuery = query;
    notifyListeners();
  }

  void setSortMode(SortMode mode) {
    _sortMode = mode;
    _prefs.setInt(_sortModeKey, mode.index);
    notifyListeners();
  }

  Future<void> toggleTheme() async {
    _themeMode = _themeMode == ThemeMode.light
        ? ThemeMode.dark
        : ThemeMode.light;
    notifyListeners();
    await _prefs.setInt(themeKey, _themeMode.index);
  }

  Future<void> setSeedColor(Color color) async {
    _seedColor = color;
    notifyListeners();
    await _prefs.setInt(colorKey, color.toARGB32());
  }

  void toggleShowOnlyFavorites() {
    _showOnlyFavorites = !_showOnlyFavorites;
    notifyListeners();
  }

  void toggleShowDrafts() {
    _showDrafts = !_showDrafts;
    notifyListeners();
  }

  void setEmojiFilter(String? emoji) {
    _emojiFilter = _emojiFilter == emoji ? null : emoji;
    notifyListeners();
  }

  Future<void> signOut() async {
    await _authService.signOut();
    _isAppUnlocked = false;
    notifyListeners();
  }

  void _checkAchievements() {
    void unlock(String key) {
      if (_unlockedAchievements.add(key)) {
        final a = achievements[key]!;
        _xp += a['xp'] as int;
        _prefs.setInt(_xpKey, _xp);
        _prefs.setStringList(_achievementsKey, _unlockedAchievements.toList());
      }
    }

    if (_entries.any((e) => !e.isDraft)) unlock('first_entry');
    if (_currentStreak >= 3) unlock('streak_3');
    if (_currentStreak >= 7) unlock('streak_7');
    if (_currentStreak >= 30) unlock('streak_30');
    if (_entries.length >= 10) unlock('entries_10');
    if (_entries.length >= 50) unlock('entries_50');
    if (_entries.length >= 100) unlock('entries_100');
    if (_entries.where((e) => e.isFavorite).length >= 5) unlock('favorites_5');
    if (_entries.any((e) => e.isDraft)) unlock('draft_first');
    if (_entries.any((e) => e.unlockDate != null)) unlock('time_capsule');
  }

  Future<void> setPin(String newPin) async {
    _pin = newPin;
    await _prefs.setString(pinKey, newPin);
    _isAppUnlocked = true;
    notifyListeners();
  }

  bool verifyPin(String input) {
    if (isLockedOut) {
      return false;
    }
    if (input == _pin) {
      _isAppUnlocked = true;
      _failedAttempts = 0;
      _lockedUntil = null;
      _saveLockState();
      notifyListeners();
      return true;
    }
    _failedAttempts++;
    if (_failedAttempts >= 3) {
      _lockedUntil = DateTime.now().add(const Duration(minutes: 5));
    }
    _saveLockState();
    return false;
  }

  Future<File> exportToJson() async {
    final encoded = json.encode(_entries.map((e) => e.toMap()).toList());
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/mi_diario_backup.json');
    await file.writeAsString(encoded);
    return file;
  }

  String get exportText {
    final buf = StringBuffer();
    for (final e in _entries.where((e) => !e.isDraft)) {
      final d = e.date;
      buf.writeln('${e.emoji} ${e.title}');
      buf.writeln('${d.day}/${d.month}/${d.year}');
      if (e.content.isNotEmpty) buf.writeln(e.content);
      buf.writeln('---');
    }
    return buf.toString();
  }

  int get entriesCount => _entries.length;

  Future<void> importFromJson(String jsonString) async {
    final List<dynamic> decoded = json.decode(jsonString);
    _entries.clear();
    for (final item in decoded) {
      _entries.add(DiaryEntry.fromMap(item));
    }
    _saveToPrefs();
    notifyListeners();
  }

  void _saveLockState() {
    _prefs.setInt(_failedAttemptsKey, _failedAttempts);
    if (_lockedUntil != null) {
      _prefs.setInt(_lockedUntilKey, _lockedUntil!.millisecondsSinceEpoch);
    } else {
      _prefs.remove(_lockedUntilKey);
    }
  }

  Future<String?> authenticateBiometrically() async {
    final LocalAuthentication auth = LocalAuthentication();
    try {
      final bool canCheckBiometrics = await auth.canCheckBiometrics;
      final bool isDeviceSupported = await auth.isDeviceSupported();
      if (!isDeviceSupported || !canCheckBiometrics) {
        return 'La biometría no está disponible.';
      }
      final bool didAuthenticate = await auth.authenticate(
        localizedReason: 'Desbloquea tu diario con tu huella o rostro',
        options: const AuthenticationOptions(
          stickyAuth: true,
          biometricOnly: true,
        ),
      );
      if (didAuthenticate) {
        _isAppUnlocked = true;
        notifyListeners();
        return null;
      }
      return 'Autenticación fallida.';
    } catch (e) {
      return 'Error de seguridad: $e';
    }
  }

  void _updateStreak() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    if (_lastEntryDate == null) {
      _currentStreak = 1;
    } else {
      final diff = today.difference(_lastEntryDate!).inDays;
      if (diff == 1) {
        _currentStreak++;
      } else if (diff > 1) {
        _currentStreak = 1;
      }
    }
    _lastEntryDate = today;
    _prefs.setInt(_streakKey, _currentStreak);
    _prefs.setInt(_lastEntryDateKey, today.millisecondsSinceEpoch);
  }

  bool checkAutoLock() {
    if (_pin == null || !_isAppUnlocked) {
      return false;
    }
    if (DateTime.now().difference(_lastActivity).inMinutes >=
        _autoLockMinutes) {
      _isAppUnlocked = false;
      notifyListeners();
      return true;
    }
    return false;
  }

  DiaryEntry? get randomEntry {
    final unlocked = _entries.where((e) => !e.isLocked).toList();
    return unlocked.isEmpty
        ? null
        : unlocked[Random().nextInt(unlocked.length)];
  }

  Map<String, int> get moodStats {
    final stats = <String, int>{};
    for (final entry in _entries) {
      stats[entry.emoji] = (stats[entry.emoji] ?? 0) + 1;
    }
    return stats;
  }

  List<DiaryEntry> get allEntries => List.unmodifiable(_entries);

  void setFontSize(double size) async {
    _fontSize = size;
    notifyListeners();
    await _prefs.setDouble(fontSizeKey, size);
  }

  void updateEntry(
    String id,
    String title,
    String content,
    String emoji, {
    DateTime? unlockDate,
    String? imageUrl,
  }) {
    final index = _entries.indexWhere((e) => e.id == id);
    if (index != -1) {
      final existing = _entries[index];
      _entries[index] = DiaryEntry(
        id: id,
        title: title,
        content: content,
        date: existing.date,
        emoji: emoji,
        isFavorite: existing.isFavorite,
        unlockDate: unlockDate,
        imageUrl: imageUrl ?? existing.imageUrl,
      );
      _saveToPrefs();
      _syncToCloud();
      _checkAchievements();
      notifyListeners();
    }
  }

  void toggleFavorite(String id) {
    final index = _entries.indexWhere((e) => e.id == id);
    if (index != -1) {
      final entry = _entries[index];
      _entries[index] = entry.copyWith(isFavorite: !entry.isFavorite);
      _saveToPrefs();
      _syncToCloud();
      _checkAchievements();
      notifyListeners();
    }
  }
}
