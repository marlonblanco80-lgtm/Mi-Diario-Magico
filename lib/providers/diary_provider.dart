import 'dart:async';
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
  DateTime? _filterFromDate;
  DateTime? _filterToDate;
  String _themePreset;
  bool _useGradientBackground;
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
  static const themePresetKey = 'diary_theme_preset';
  static const gradientBgKey = 'diary_gradient_bg';
  static const _failedAttemptsKey = 'diary_pin_failed_attempts';
  static const _lockedUntilKey = 'diary_pin_locked_until';
  static const _sortModeKey = 'diary_sort_mode';
  static const _lastActivityKey = 'diary_last_activity';
  static const _streakKey = 'diary_streak';
  static const _lastEntryDateKey = 'diary_last_entry_date';
  static const _xpKey = 'diary_xp';
  static const _achievementsKey = 'diary_achievements';
  static const _deletedIdsKey = 'diary_deleted_ids';
  static const _autoLockMinutes = 5;

  final AuthService _authService = AuthService();
  final FirestoreService _firestoreService = FirestoreService();
  bool _syncing = false;
  Timer? _syncTimer;
  static const _syncInterval = Duration(minutes: 5);
  final Set<String> _deletedIds = {};
  final List<void Function()> _syncRetryQueue = [];

  AuthService get authService => _authService;
  bool get syncing => _syncing;

  void startPeriodicSync() {
    _syncTimer?.cancel();
    _syncTimer = Timer.periodic(_syncInterval, (_) => _syncToCloud());
  }

  void stopPeriodicSync() {
    _syncTimer?.cancel();
    _syncTimer = null;
  }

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
        _themePreset = prefs.getString(themePresetKey) ?? 'morado',
        _useGradientBackground = prefs.getBool(gradientBgKey) ?? false,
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
    _deletedIds.addAll(prefs.getStringList(_deletedIdsKey) ?? []);
    final presetColor = themePresets[_themePreset]?['color'] as int?;
    if (presetColor != null) {
      _seedColor = Color(presetColor);
    }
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
      final q = _searchQuery.toLowerCase();
      filtered = filtered.where(
        (e) =>
            e.title.toLowerCase().contains(q) ||
            e.content.toLowerCase().contains(q) ||
            e.emoji.contains(_searchQuery),
      );
    }
    if (_filterFromDate != null) {
      filtered = filtered.where((e) => e.date.isAfter(_filterFromDate!.subtract(const Duration(days: 1))));
    }
    if (_filterToDate != null) {
      filtered = filtered.where((e) => e.date.isBefore(_filterToDate!.add(const Duration(days: 1))));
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
        lastModified: DateTime.now(),
      );
      _saveToPrefs();
      _syncToCloud();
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
    notifyListeners();
    try {
      final unsyncedDeletions = Set<String>.from(_deletedIds);
      for (final id in unsyncedDeletions) {
        try {
          await _firestoreService.saveTombstone(id);
          _deletedIds.remove(id);
        } catch (_) {}
      }
      await _prefs.setStringList(_deletedIdsKey, _deletedIds.toList());

      for (final entry in _entries) {
        try {
          final cloudEntry = await _firestoreService.getEntry(entry.id);
          if (cloudEntry == null || entry.lastModified.isAfter(cloudEntry.lastModified)) {
            await _firestoreService.saveEntry(entry);
          }
        } catch (e) {
          developer.log('Error syncing entry ${entry.id}: $e', name: 'app.diary');
        }
      }

      await _processRetryQueue();
    } catch (e) {
      developer.log('Error syncing to cloud: $e', name: 'app.diary');
    } finally {
      _syncing = false;
      notifyListeners();
    }
  }

  Future<void> _processRetryQueue() async {
    if (_syncRetryQueue.isEmpty) return;
    final currentQueue = List<void Function()>.from(_syncRetryQueue);
    _syncRetryQueue.clear();
    for (final retry in currentQueue) {
      try {
        retry();
      } catch (e) {
        _syncRetryQueue.add(retry);
      }
    }
  }

  Future<void> loadFromCloud() => _loadFromCloud();

  Future<void> _loadFromCloud() async {
    if (!_authService.isSignedIn) return;
    startPeriodicSync();
    _syncing = true;
    notifyListeners();
    try {
      final cloudEntries = await _firestoreService.loadEntries();
      final cloudTombstones = await _firestoreService.loadTombstones();

      _entries.removeWhere((e) => cloudTombstones.contains(e.id));

      if (cloudEntries.isEmpty) {
        _syncToCloud();
        return;
      }

      final localById = {for (final e in _entries) e.id: e};
      final merged = <String, DiaryEntry>{};
      final cloudIds = <String>{};

      for (final cloudEntry in cloudEntries) {
        if (cloudTombstones.contains(cloudEntry.id)) continue;
        if (_deletedIds.contains(cloudEntry.id)) {
          await _firestoreService.saveTombstone(cloudEntry.id);
          continue;
        }
        cloudIds.add(cloudEntry.id);
        final localEntry = localById[cloudEntry.id];
        if (localEntry == null) {
          merged[cloudEntry.id] = cloudEntry;
        } else {
          merged[cloudEntry.id] = localEntry.lastModified.isAfter(cloudEntry.lastModified)
              ? localEntry
              : cloudEntry;
        }
      }

      for (final localEntry in _entries) {
        if (!cloudIds.contains(localEntry.id)) {
          merged[localEntry.id] = localEntry;
          await _firestoreService.saveEntry(localEntry);
        }
      }

      for (final id in _deletedIds) {
        if (!cloudTombstones.contains(id)) {
          await _firestoreService.saveTombstone(id);
        }
      }

      _entries
        ..clear()
        ..addAll(merged.values);
      _saveToPrefs();
      notifyListeners();
    } catch (e) {
      developer.log('Error loading from cloud: $e', name: 'app.diary');
    } finally {
      _syncing = false;
      notifyListeners();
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
  DateTime? get filterFromDate => _filterFromDate;
  DateTime? get filterToDate => _filterToDate;
  Set<String> get unlockedAchievements => _unlockedAchievements;
  SortMode get sortMode => _sortMode;

  static const moodEmojis = ['✨', '😊', '😢', '😡', '🎉', '🥰', '😴', '🤔', '🌟', '💪', '🎂', '🏆', '📚', '🎵', '🌈', '🌙'];

  static const themePresets = {
    'morado': {'name': 'Morado Mágico', 'color': 0xFF6A1B9A},
    'rosa': {'name': 'Rosa Dulce', 'color': 0xFFD81B60},
    'azul': {'name': 'Azul Oceano', 'color': 0xFF1565C0},
    'verde': {'name': 'Verde Bosque', 'color': 0xFF2E7D32},
    'naranja': {'name': 'Naranja Sol', 'color': 0xFFE65100},
    'rojo': {'name': 'Rojo Pasión', 'color': 0xFFC62828},
    'teal': {'name': 'Teal Aventura', 'color': 0xFF00695C},
    'indigo': {'name': 'Índigo Nocturno', 'color': 0xFF283593},
  };

  String get themePreset => _themePreset;
  bool get useGradientBackground => _useGradientBackground;

  Future<void> setThemePreset(String preset) async {
    if (!themePresets.containsKey(preset)) return;
    _themePreset = preset;
    final colorValue = themePresets[preset]!['color'] as int;
    _seedColor = Color(colorValue);
    await _prefs.setString(themePresetKey, preset);
    await _prefs.setInt(colorKey, _seedColor.toARGB32());
    notifyListeners();
  }

  Future<void> setUseGradientBackground(bool value) async {
    _useGradientBackground = value;
    await _prefs.setBool(gradientBgKey, value);
    notifyListeners();
  }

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

  Future<void> deleteEntry(String id) async {
    _entries.removeWhere((entry) => entry.id == id);
    _deletedIds.add(id);
    await _prefs.setStringList(_deletedIdsKey, _deletedIds.toList());
    _saveToPrefs();
    await _firestoreService.deleteEntry(id);
    await _firestoreService.saveTombstone(id);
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

  void setDateFilter(DateTime? from, DateTime? to) {
    _filterFromDate = from;
    _filterToDate = to;
    notifyListeners();
  }

  void clearDateFilter() {
    _filterFromDate = null;
    _filterToDate = null;
    notifyListeners();
  }

  Future<void> signOut() async {
    stopPeriodicSync();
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
      _entries[index] = DiaryEntry(
        id: id,
        title: title,
        content: content,
        date: _entries[index].date,
        emoji: emoji,
        isFavorite: _entries[index].isFavorite,
        unlockDate: unlockDate,
        imageUrl: imageUrl,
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
