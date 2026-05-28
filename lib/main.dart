import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:audioplayers/audioplayers.dart';
import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> main() async {
  // Asegurarse de que Flutter esté inicializado
  WidgetsFlutterBinding.ensureInitialized();

  // Cargar todos los datos necesarios antes de correr la app
  final prefs = await SharedPreferences.getInstance();
  final pin = prefs.getString(DiaryProvider._pinKey);
  final themeIndex = prefs.getInt(DiaryProvider._themeKey);
  final themeMode =
      themeIndex != null ? ThemeMode.values[themeIndex] : ThemeMode.system;
  final colorValue = prefs.getInt(DiaryProvider._colorKey);
  final seedColor = colorValue != null ? Color(colorValue) : Colors.deepPurple;
  final fontSize = prefs.getDouble(DiaryProvider._fontSizeKey) ?? 18.0;
  final String? entriesJson = prefs.getString(DiaryProvider._storageKey);
  final List<DiaryEntry> entries = (entriesJson != null)
      ? (json.decode(entriesJson) as List<dynamic>)
          .map((item) => DiaryEntry.fromMap(item))
          .toList()
      : [];

  runApp(
    ChangeNotifierProvider(
      // Pasar los valores iniciales al constructor del Provider
      create: (context) => DiaryProvider(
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

/// Modelo de datos para una entrada del diario
class DiaryEntry {
  final String id;
  final String title;
  final String content;
  final DateTime date;
  final String emoji;
  final bool isFavorite;
  final DateTime? unlockDate;

  DiaryEntry({
    required this.id,
    required this.title,
    required this.content,
    required this.date,
    required this.emoji,
    this.isFavorite = false,
    this.unlockDate,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'content': content,
      'date': date.toIso8601String(),
      'emoji': emoji,
      'isFavorite': isFavorite,
      'unlockDate': unlockDate?.toIso8601String(),
    };
  }

  factory DiaryEntry.fromMap(Map<String, dynamic> map) {
    return DiaryEntry(
      id: map['id'],
      title: map['title'],
      content: map['content'],
      date: DateTime.parse(map['date']),
      emoji: map['emoji'] ?? '✨',
      isFavorite: map['isFavorite'] ?? false,
      unlockDate:
          map['unlockDate'] != null ? DateTime.parse(map['unlockDate']) : null,
    );
  }

  bool get isLocked => unlockDate != null && unlockDate!.isAfter(DateTime.now());
}

class DiaryProvider with ChangeNotifier {
  final List<DiaryEntry> _entries;
  String? _pin;
  bool _isAppUnlocked = false;
  String _searchQuery = '';
  ThemeMode _themeMode;
  Color _seedColor;
  double _fontSize;
  bool _showOnlyFavorites = false;

  static const _storageKey = 'diary_entries';
  static const _pinKey = 'diary_pin';
  static const _themeKey = 'diary_theme';
  static const _colorKey = 'diary_color';
  static const _fontSizeKey = 'diary_font_size';

  // Constructor que acepta los datos iniciales
  DiaryProvider({
    List<DiaryEntry>? initialEntries,
    String? initialPin,
    ThemeMode? initialThemeMode,
    Color? initialSeedColor,
    double? initialFontSize,
  })  : _entries = initialEntries ?? [],
        _pin = initialPin,
        _themeMode = initialThemeMode ?? ThemeMode.system,
        _seedColor = initialSeedColor ?? Colors.deepPurple,
        _fontSize = initialFontSize ?? 18.0;

  List<DiaryEntry> get entries {
    Iterable<DiaryEntry> filtered = _entries;
    if (_showOnlyFavorites) {
      filtered = filtered.where((e) => e.isFavorite);
    }
    if (_searchQuery.isNotEmpty) {
      filtered = filtered.where((e) {
        return e.title.toLowerCase().contains(_searchQuery.toLowerCase()) ||
            e.content.toLowerCase().contains(_searchQuery.toLowerCase());
      });
    }
    return filtered.toList();
  }

  bool get isLocked => _pin != null && !_isAppUnlocked;
  bool get hasPin => _pin != null;
  String get searchQuery => _searchQuery;
  ThemeMode get themeMode => _themeMode;
  Color get seedColor => _seedColor;
  double get fontSize => _fontSize;
  bool get showOnlyFavorites => _showOnlyFavorites;

  void toggleShowOnlyFavorites() {
    _showOnlyFavorites = !_showOnlyFavorites;
    notifyListeners();
  }

  Future<void> setFontSize(double size) async {
    _fontSize = size;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_fontSizeKey, size);
  }

  Future<void> setSeedColor(Color color) async {
    _seedColor = color;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_colorKey, color.toARGB32());
  }

  Future<void> toggleTheme() async {
    _themeMode =
        _themeMode == ThemeMode.light ? ThemeMode.dark : ThemeMode.light;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_themeKey, _themeMode.index);
  }

  void setSearchQuery(String query) {
    _searchQuery = query;
    notifyListeners();
  }

  void addEntry(String title, String content, String emoji,
      {DateTime? unlockDate}) {
    final newEntry = DiaryEntry(
      id: DateTime.now().toString(),
      title: title,
      content: content,
      date: DateTime.now(),
      emoji: emoji,
      isFavorite: false,
      unlockDate: unlockDate,
    );
    _entries.insert(0, newEntry);
    _saveToPrefs();
    notifyListeners();
  }

  void updateEntry(String id, String title, String content, String emoji,
      {DateTime? unlockDate}) {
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
      );
      _saveToPrefs();
      notifyListeners();
    }
  }

  void toggleFavorite(String id) {
    final index = _entries.indexWhere((e) => e.id == id);
    if (index != -1) {
      final entry = _entries[index];
      _entries[index] = entry.copyWithFavorite(!entry.isFavorite);
      _saveToPrefs();
      notifyListeners();
    }
  }

  bool verifyPin(String input) {
    if (input == _pin) {
      _isAppUnlocked = true;
      notifyListeners();
      return true;
    }
    return false;
  }

  Future<void> setPin(String newPin) async {
    _pin = newPin;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_pinKey, newPin);
    _isAppUnlocked = true;
    notifyListeners();
  }

  Future<void> _saveToPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final String encoded =
          json.encode(_entries.map((e) => e.toMap()).toList());
      await prefs.setString(_storageKey, encoded);
    } catch (e) {
      developer.log('Error guardando entradas: $e', name: 'app.diary');
    }
  }

  void deleteEntry(String id) {
    _entries.removeWhere((entry) => entry.id == id);
    _saveToPrefs();
    notifyListeners();
  }
}

extension DiaryEntryExtension on DiaryEntry {
  DiaryEntry copyWithFavorite(bool isFavorite) {
    return DiaryEntry(
      id: id,
      title: title,
      content: content,
      date: date,
      emoji: emoji,
      isFavorite: isFavorite,
      unlockDate: unlockDate,
    );
  }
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

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final diaryProvider = Provider.of<DiaryProvider>(context);
    return diaryProvider.isLocked
        ? const PinLockScreen()
        : const DiaryHomeScreen();
  }
}

class DiaryHomeScreen extends StatefulWidget {
  const DiaryHomeScreen({super.key});

  @override
  State<DiaryHomeScreen> createState() => _DiaryHomeScreenState();
}

class _DiaryHomeScreenState extends State<DiaryHomeScreen> {
  bool _isSearching = false;
  final _searchController = TextEditingController();

  void _showSetPinDialog(BuildContext context) {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Seguridad Mágica'),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          obscureText: true,
          decoration: const InputDecoration(hintText: 'Nuevo PIN (ej. 1234)'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () {
              if (controller.text.isNotEmpty) {
                Provider.of<DiaryProvider>(context, listen: false)
                    .setPin(controller.text);
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('PIN guardado con éxito.')),
                );
              }
            },
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
  }

  void _showColorPicker(BuildContext context, DiaryProvider provider) {
    final colors = [
      Colors.deepPurple,
      Colors.pink,
      Colors.blue,
      Colors.green,
    ];

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Elige tu color mágico'),
        content: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: colors.map((c) {
            return GestureDetector(
              onTap: () {
                provider.setSeedColor(c);
                Navigator.pop(context);
              },
              child: CircleAvatar(
                backgroundColor: c,
                radius: 20,
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final diaryProvider = Provider.of<DiaryProvider>(context);

    return AnimatedTheme(
      data: Theme.of(context),
      duration: const Duration(milliseconds: 500),
      child: Scaffold(
        appBar: AppBar(
          title: _isSearching
              ? TextField(
                  controller: _searchController,
                  autofocus: true,
                  decoration: const InputDecoration(
                    hintText: 'Buscar historias...',
                    border: InputBorder.none,
                  ),
                  onChanged: (value) => diaryProvider.setSearchQuery(value),
                )
              : const Text('✨ Mi Diario Mágico ✨'),
          actions: [
            IconButton(
              icon: Icon(_isSearching ? Icons.close : Icons.search),
              onPressed: () {
                setState(() {
                  _isSearching = !_isSearching;
                  if (!_isSearching) {
                    _searchController.clear();
                    diaryProvider.setSearchQuery('');
                  }
                });
              },
            ),
            IconButton(
              icon: const Icon(Icons.palette_outlined),
              onPressed: () => _showColorPicker(context, diaryProvider),
              tooltip: 'Color del tema',
            ),
            IconButton(
              icon: Icon(
                diaryProvider.showOnlyFavorites
                    ? Icons.favorite
                    : Icons.favorite_border,
                color: diaryProvider.showOnlyFavorites ? Colors.red : null,
              ),
              onPressed: () => diaryProvider.toggleShowOnlyFavorites(),
              tooltip: 'Mostrar favoritos',
            ),
            IconButton(
              icon: Icon(diaryProvider.themeMode == ThemeMode.dark
                  ? Icons.light_mode
                  : Icons.dark_mode),
              onPressed: () => diaryProvider.toggleTheme(),
              tooltip: 'Cambiar tema',
            ),
            IconButton(
              icon: Icon(diaryProvider.hasPin ? Icons.lock : Icons.lock_open),
              onPressed: () => _showSetPinDialog(context),
            ),
          ],
        ),
        body: diaryProvider.entries.isEmpty
            ? const Center(child: Text('Aún no tienes historias mágicas...'))
            : ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: diaryProvider.entries.length,
                itemBuilder: (context, index) {
                  final entry = diaryProvider.entries[index];
                  final isLocked = entry.isLocked;
                  return Dismissible(
                    key: Key(entry.id),
                    direction: DismissDirection.endToStart,
                    background: Container(
                      margin: const EdgeInsets.only(bottom: 16),
                      decoration: BoxDecoration(
                        color: Colors.redAccent,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      alignment: Alignment.centerRight,
                      padding: const EdgeInsets.only(right: 20),
                      child:
                          const Icon(Icons.delete_sweep, color: Colors.white),
                    ),
                    onDismissed: (direction) {
                      diaryProvider.deleteEntry(entry.id);
                    },
                    child: Card(
                      elevation: 4,
                      margin: const EdgeInsets.only(bottom: 16),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20)),
                      child: ListTile(
                        leading: Text(isLocked ? '🔒' : entry.emoji,
                            style: const TextStyle(fontSize: 28)),
                        title: Text(
                            isLocked ? 'Cápsula del Tiempo' : entry.title,
                            style:
                                const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text(
                            isLocked
                                ? 'Se desbloquea el ${entry.unlockDate!.day}/${entry.unlockDate!.month}'
                                : entry.content,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: Icon(
                                entry.isFavorite
                                    ? Icons.favorite
                                    : Icons.favorite_border,
                                color: entry.isFavorite ? Colors.red : null,
                              ),
                              onPressed: () =>
                                  diaryProvider.toggleFavorite(entry.id),
                            ),
                            IconButton(
                              icon: const Icon(Icons.edit,
                                  color: Colors.blueAccent),
                              onPressed: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) =>
                                        AddEntryScreen(entry: entry),
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
                        onTap: () {
                          if (isLocked) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                  content: Text(
                                      'Esta historia aún está viajando en el tiempo... ⏳')),
                            );
                          } else {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) =>
                                    EntryDetailScreen(entry: entry),
                              ),
                            );
                          }
                        },
                      ),
                    ),
                  );
                },
              ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => const AddEntryScreen()),
            );
          },
          icon: const Icon(Icons.auto_awesome),
          label: const Text('Nueva Historia'),
        ),
      ),
    );
  }
}

class PinLockScreen extends StatefulWidget {
  const PinLockScreen({super.key});

  @override
  State<PinLockScreen> createState() => _PinLockScreenState();
}

class _PinLockScreenState extends State<PinLockScreen> {
  final _pinController = TextEditingController();

  void _submit() {
    final provider = Provider.of<DiaryProvider>(context, listen: false);
    if (!provider.verifyPin(_pinController.text)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('PIN incorrecto.')),
      );
      _pinController.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedTheme(
      data: Theme.of(context),
      duration: const Duration(milliseconds: 500),
      child: Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(40.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.lock_person,
                    size: 80, color: Colors.deepPurple),
                const SizedBox(height: 20),
                const Text('Diario Protegido',
                    style:
                        TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
                const SizedBox(height: 30),
                TextField(
                  controller: _pinController,
                  obscureText: true,
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  decoration:
                      const InputDecoration(hintText: 'Ingresa tu PIN'),
                  onSubmitted: (_) => _submit(),
                ),
                const SizedBox(height: 30),
                ElevatedButton(
                    onPressed: _submit, child: const Text('Desbloquear')),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class EntryDetailScreen extends StatelessWidget {
  final DiaryEntry entry;
  final GlobalKey _globalKey = GlobalKey();

  EntryDetailScreen({super.key, required this.entry});

  Future<void> _shareEntryAsImage(BuildContext context) async {
    try {
      RenderRepaintBoundary boundary =
          _globalKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
      ui.Image image = await boundary.toImage(pixelRatio: 3.0);
      ByteData? byteData =
          await image.toByteData(format: ui.ImageByteFormat.png);
      Uint8List pngBytes = byteData!.buffer.asUint8List();

      final directory = await getTemporaryDirectory();
      final imagePath =
          await File('${directory.path}/mi_historia_magica.png').create();
      await imagePath.writeAsBytes(pngBytes);

      if (!context.mounted) return;
      await Share.shareXFiles([XFile(imagePath.path)],
          text: 'Mira mi historia mágica ✨');
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('No se pudo crear la imagen mágica 😔')),
      );
    }
  }

  void _showFontSizeDialog(BuildContext context, DiaryProvider provider) {
    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Tamaño de letra'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  const Icon(Icons.text_fields, size: 16),
                  Expanded(
                    child: Slider(
                      value: provider.fontSize,
                      min: 14,
                      max: 32,
                      onChanged: (value) {
                        provider.setFontSize(value);
                        setDialogState(() {});
                      },
                    ),
                  ),
                  const Icon(Icons.text_fields, size: 28),
                ],
              ),
              Text('${provider.fontSize.toInt()} px'),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final diaryProvider = Provider.of<DiaryProvider>(context);

    return AnimatedTheme(
      data: Theme.of(context),
      duration: const Duration(milliseconds: 500),
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Leyendo mi historia'),
          actions: [
            IconButton(
              icon: const Icon(Icons.share),
              onPressed: () => _shareEntryAsImage(context),
              tooltip: 'Compartir como imagen',
            ),
            IconButton(
              icon: const Icon(Icons.format_size),
              onPressed: () => _showFontSizeDialog(context, diaryProvider),
              tooltip: 'Ajustar tamaño de letra',
            ),
          ],
        ),
        body: RepaintBoundary(
          key: _globalKey,
          child: Container(
            color: Theme.of(context).scaffoldBackgroundColor,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(entry.emoji, style: const TextStyle(fontSize: 40)),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Text(
                          entry.title,
                          style: GoogleFonts.oswald(
                            fontSize: 32,
                            fontWeight: FontWeight.bold,
                            color: colorScheme.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(Icons.calendar_today,
                          size: 16, color: colorScheme.secondary),
                      const SizedBox(width: 8),
                      Text(
                        "${entry.date.day}/${entry.date.month}/${entry.date.year}",
                        style: TextStyle(
                          color: colorScheme.secondary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 48),
                  Text(
                    entry.content,
                    style: GoogleFonts.openSans(
                      fontSize: diaryProvider.fontSize,
                      height: 1.6,
                      color: colorScheme.onSurface,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class AddEntryScreen extends StatefulWidget {
  final DiaryEntry? entry;

  const AddEntryScreen({super.key, this.entry});

  @override
  State<AddEntryScreen> createState() => _AddEntryScreenState();
}

class _AddEntryScreenState extends State<AddEntryScreen> {
  late final TextEditingController _titleController;
  late final TextEditingController _contentController;
  String _selectedEmoji = '😊';
  late ConfettiController _confettiController;
  DateTime? _unlockDate;
  final AudioPlayer _audioPlayer = AudioPlayer();

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.entry?.title ?? '');
    _contentController =
        TextEditingController(text: widget.entry?.content ?? '');
    _selectedEmoji = widget.entry?.emoji ?? '😊';
    _unlockDate = widget.entry?.unlockDate;
    _confettiController =
        ConfettiController(duration: const Duration(seconds: 1));
  }

  @override
  void dispose() {
    _titleController.dispose();
    _contentController.dispose();
    _confettiController.dispose();
    _audioPlayer.dispose();
    super.dispose();
  }

  Future<void> _saveEntry() async {
    if (_titleController.text.isEmpty || _contentController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Por favor, escribe algo mágico.')),
      );
      return;
    }

    try {
      await _audioPlayer.play(AssetSource('sounds/magic_save.mp3'));
    } catch (e) {
      developer.log('Error de audio: $e', name: 'app.diary', error: e);
    }

    if (!mounted) return;
    final provider = Provider.of<DiaryProvider>(context, listen: false);
    if (widget.entry == null) {
      provider.addEntry(_titleController.text, _contentController.text,
          _selectedEmoji, unlockDate: _unlockDate);
    } else {
      provider.updateEntry(widget.entry!.id, _titleController.text,
          _contentController.text, _selectedEmoji, unlockDate: _unlockDate);
    }

    if (_selectedEmoji == '✨') {
      _confettiController.play();
      Future.delayed(const Duration(seconds: 1, milliseconds: 500), () {
        if (mounted) Navigator.pop(context);
      });
    } else {
      if (!mounted) return;
      Navigator.pop(context);
    }
  }

  Future<void> _pickUnlockDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now().add(const Duration(days: 1)),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      helpText: '¿Cuándo se desbloquea esta cápsula?',
    );
    if (picked != null) {
      setState(() {
        _unlockDate = picked;
      });
    }
  }

  Widget _buildEmojiSelector() {
    final emojis = ['😊', '😢', '🤩', '😴', '😠', '🌈', '✨'];
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: emojis.map((emoji) {
        final isSelected = _selectedEmoji == emoji;
        return GestureDetector(
          onTap: () => setState(() => _selectedEmoji = emoji),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: isSelected
                  ? Colors.deepPurple.withAlpha(40)
                  : Colors.transparent,
              shape: BoxShape.circle,
              border: Border.all(
                color: isSelected ? Colors.deepPurple : Colors.transparent,
                width: 2,
              ),
            ),
            child: Text(emoji, style: const TextStyle(fontSize: 26)),
          ),
        );
      }).toList(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.entry != null;

    return AnimatedTheme(
      data: Theme.of(context),
      duration: const Duration(milliseconds: 500),
      child: Scaffold(
        appBar: AppBar(
          title: Text(
              isEditing ? 'Editando mi historia' : 'Escribir en mi Diario'),
        ),
        body: Stack(
          children: [
            Padding(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                children: [
                  const Text('¿Cómo te sientes hoy?',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 10),
                  _buildEmojiSelector(),
                  const SizedBox(height: 25),
                  TextField(
                    controller: _titleController,
                    decoration: InputDecoration(
                      hintText: 'Título de hoy...',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(15),
                      ),
                      filled: true,
                      fillColor: Colors.deepPurple.withAlpha(15),
                    ),
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 20),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.hourglass_empty),
                    title: const Text('¿Cápsula del Tiempo?'),
                    subtitle: Text(_unlockDate == null
                        ? 'Sin fecha de desbloqueo'
                        : 'Se desbloquea: ${_unlockDate!.day}/${_unlockDate!.month}/${_unlockDate!.year}'),
                    trailing: TextButton(
                        onPressed: _pickUnlockDate,
                        child: const Text('Configurar')),
                  ),
                  const SizedBox(height: 10),
                  Expanded(
                    child: TextField(
                      controller: _contentController,
                      maxLines: null,
                      expands: true,
                      textAlignVertical: TextAlignVertical.top,
                      decoration: InputDecoration(
                        hintText: 'Cuéntame tu día...',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(15),
                        ),
                        filled: true,
                        fillColor: Colors.deepPurple.withAlpha(15),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _saveEntry,
                      child: Text(isEditing
                          ? 'Actualizar Momento Mágico'
                          : 'Guardar Momento Mágico'),
                    ),
                  ),
                ],
              ),
            ),
            Align(
              alignment: Alignment.topCenter,
              child: ConfettiWidget(
                confettiController: _confettiController,
                blastDirectionality: BlastDirectionality.explosive,
                shouldLoop: false,
                colors: const [
                  Colors.amber,
                  Colors.yellow,
                  Colors.orange,
                  Colors.white
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
