import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import '../models/diary_entry.dart';
import '../providers/diary_provider.dart';
import '../services/notification_service.dart';
import '../services/storage_service.dart';
import 'stats_screen.dart';

class DiaryHomeScreen extends StatelessWidget {
  const DiaryHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<DiaryProvider>(
      builder: (context, provider, _) {
        return Scaffold(
          appBar: AppBar(
            title: const Text('Mi Diario Mágico'),
            actions: [
              if (provider.syncing)
                const Padding(
                  padding: EdgeInsets.only(right: 8),
                  child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
                ),
              IconButton(
                icon: Icon(
                  provider.searchQuery.isEmpty ? Icons.search : Icons.search_off,
                ),
                onPressed: () {
                  if (provider.searchQuery.isNotEmpty) {
                    provider.setSearchQuery('');
                  } else {
                    _showSearch(context, provider);
                  }
                },
              ),
              IconButton(
                icon: Icon(
                  provider.showOnlyFavorites ? Icons.favorite : Icons.favorite_border,
                  color: provider.showOnlyFavorites ? Colors.red : null,
                ),
                onPressed: () => provider.toggleShowOnlyFavorites(),
                tooltip: 'Solo favoritos',
              ),
              IconButton(
                icon: Icon(
                  Icons.calendar_month,
                  color: provider.filterFromDate != null || provider.filterToDate != null
                      ? Theme.of(context).colorScheme.primary
                      : null,
                ),
                onPressed: () => _showDateFilter(context, provider),
                tooltip: 'Filtrar por fecha',
              ),
              PopupMenuButton<SortMode>(
                initialValue: provider.sortMode,
                onSelected: (mode) => provider.setSortMode(mode),
                icon: const Icon(Icons.sort),
                itemBuilder: (context) => [
                  const PopupMenuItem(value: SortMode.newest, child: Text('Más recientes')),
                  const PopupMenuItem(value: SortMode.oldest, child: Text('Más antiguos')),
                  const PopupMenuItem(value: SortMode.alphabetical, child: Text('Alfabético')),
                  const PopupMenuItem(value: SortMode.favoritesFirst, child: Text('Favoritos primero')),
                ],
              ),
              PopupMenuButton<String>(
                icon: const Icon(Icons.more_vert),
                onSelected: (v) async {
                  if (v == 'stats') {
                    Navigator.push(context, MaterialPageRoute(builder: (_) => const StatsScreen()));
                  } else if (v == 'export') {
                    await Share.share(provider.exportText, subject: 'Mi Diario Mágico');
                  } else if (v == 'reminder') {
                    _showReminderSettings(context);
                  } else if (v == 'customize') {
                    _showCustomizeDialog(context, provider);
                  } else if (v == 'signout') {
                    await provider.signOut();
                  }
                },
                itemBuilder: (context) => [
                  const PopupMenuItem(value: 'stats', child: ListTile(leading: Icon(Icons.bar_chart), title: Text('Estadísticas'))),
                  const PopupMenuItem(value: 'customize', child: ListTile(leading: Icon(Icons.palette), title: Text('Personalizar'))),
                  const PopupMenuItem(value: 'export', child: ListTile(leading: Icon(Icons.share), title: Text('Compartir diario'))),
                  const PopupMenuItem(value: 'reminder', child: ListTile(leading: Icon(Icons.notifications), title: Text('Recordatorio'))),
                  if (provider.authService.isSignedIn)
                    const PopupMenuItem(value: 'signout', child: ListTile(leading: Icon(Icons.logout), title: Text('Cerrar sesión'))),
                ],
              ),
              IconButton(
                icon: Icon(provider.themeMode == ThemeMode.dark ? Icons.light_mode : Icons.dark_mode),
                onPressed: () => provider.toggleTheme(),
                tooltip: 'Cambiar tema',
              ),
            ],
          ),
          body: Container(
            decoration: provider.useGradientBackground
                ? BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Theme.of(context).colorScheme.primaryContainer.withAlpha(80),
                        Theme.of(context).colorScheme.secondaryContainer.withAlpha(80),
                        Theme.of(context).colorScheme.tertiaryContainer.withAlpha(60),
                      ],
                    ),
                  )
                : null,
            child: Column(
              children: [
                _EmojiFilterBar(provider: provider),
                if (provider.authService.isSignedIn)
                  _SyncBanner(provider: provider),
                if (provider.filterFromDate != null || provider.filterToDate != null)
                  _DateFilterChip(provider: provider),
                provider.entries.isEmpty
                    ? Expanded(
                        child: _EmptyState(
                          hasFilters: provider.searchQuery.isNotEmpty || provider.showOnlyFavorites || provider.emojiFilter != null || provider.filterFromDate != null,
                          onClearFilters: () {
                            provider.setSearchQuery('');
                            if (provider.showOnlyFavorites) provider.toggleShowOnlyFavorites();
                            if (provider.emojiFilter != null) provider.setEmojiFilter(provider.emojiFilter);
                            if (provider.filterFromDate != null || provider.filterToDate != null) provider.clearDateFilter();
                          },
                        ),
                      )
                    : Expanded(
                        child: Column(
                          children: [
                            _StatsHeader(provider: provider),
                            Expanded(
                              child: ListView.builder(
                                padding: const EdgeInsets.only(bottom: 80),
                                itemCount: provider.entries.length,
                                itemBuilder: (context, index) {
                                  final entry = provider.entries[index];
                                  return _EntryCard(entry: entry);
                                },
                              ),
                            ),
                          ],
                        ),
                      ),
              ],
            ),
          ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => _showFormDialog(context, provider),
            icon: const Icon(Icons.add),
            label: const Text('Nueva entrada'),
          ),
        );
      },
    );
  }

  void _showSearch(BuildContext context, DiaryProvider provider) {
    showSearch(context: context, delegate: _DiarySearchDelegate(provider));
  }

  void _showFormDialog(BuildContext context, DiaryProvider provider, {DiaryEntry? entry}) {
    showDialog(context: context, builder: (context) => _EntryFormDialog(provider: provider, entry: entry));
  }

  void _showCustomizeDialog(BuildContext context, DiaryProvider provider) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Personalizar'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Tema de color', style: Theme.of(context).textTheme.labelLarge),
              const SizedBox(height: 8),
              ...DiaryProvider.themePresets.entries.map((entry) {
                final color = Color(entry.value['color'] as int);
                final selected = provider.themePreset == entry.key;
                return ListTile(
                  leading: CircleAvatar(backgroundColor: color, child: selected ? const Icon(Icons.check, color: Colors.white, size: 18) : null),
                  title: Text(entry.value['name'] as String),
                  selected: selected,
                  onTap: () {
                    provider.setThemePreset(entry.key);
                    Navigator.pop(ctx);
                  },
                  contentPadding: EdgeInsets.zero,
                );
              }),
              const Divider(height: 24),
              const SizedBox(height: 8),
              Text('Fondo', style: Theme.of(context).textTheme.labelLarge),
              SwitchListTile(
                title: const Text('Fondo degradado'),
                subtitle: const Text('Usa un fondo con degradado de color'),
                value: provider.useGradientBackground,
                onChanged: (v) => provider.setUseGradientBackground(v),
                contentPadding: EdgeInsets.zero,
              ),
              const Divider(height: 24),
              Text('Tamaño de letra', style: Theme.of(context).textTheme.labelLarge),
              ListTile(
                title: Text('${provider.fontSize.toInt()} px'),
                trailing: SizedBox(
                  width: 160,
                  child: Slider(
                    value: provider.fontSize,
                    min: 12,
                    max: 28,
                    divisions: 16,
                    label: '${provider.fontSize.toInt()} px',
                    onChanged: (v) => provider.setFontSize(v),
                  ),
                ),
                contentPadding: EdgeInsets.zero,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cerrar')),
        ],
      ),
    );
  }

  Future<void> _showDateFilter(BuildContext context, DiaryProvider provider) async {
    final from = provider.filterFromDate;
    final to = provider.filterToDate;
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      initialDateRange: from != null && to != null ? DateTimeRange(start: from, end: to) : null,
      helpText: 'Filtrar por fecha',
      cancelText: 'Cancelar',
      confirmText: 'Aplicar',
    );
    if (picked != null && context.mounted) {
      provider.setDateFilter(picked.start, picked.end);
    }
  }

  Future<void> _showReminderSettings(BuildContext context) async {
    final enabled = await NotificationService.isEnabled();
    final time = await NotificationService.getTime();
    if (!context.mounted) return;
    showDialog(
      context: context,
      builder: (ctx) => _ReminderDialog(enabled: enabled, currentTime: time),
    );
  }
}

class _SyncBanner extends StatelessWidget {
  final DiaryProvider provider;
  const _SyncBanner({required this.provider});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      color: Theme.of(context).colorScheme.primaryContainer,
      child: Row(
        children: [
          Icon(Icons.cloud_done, size: 16, color: Theme.of(context).colorScheme.onPrimaryContainer),
          const SizedBox(width: 8),
          Text(
            'Sincronizado con la nube',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onPrimaryContainer),
          ),
        ],
      ),
    );
  }
}

class _DateFilterChip extends StatelessWidget {
  final DiaryProvider provider;
  const _DateFilterChip({required this.provider});

  @override
  Widget build(BuildContext context) {
    final from = provider.filterFromDate;
    final to = provider.filterToDate;
    String label;
    if (from != null && to != null) {
      label = '${from.day}/${from.month} - ${to.day}/${to.month}';
    } else if (from != null) {
      label = 'Desde ${from.day}/${from.month}/${from.year}';
    } else {
      label = 'Hasta ${to!.day}/${to.month}/${to.year}';
    }
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Row(
        children: [
          Chip(
            avatar: const Icon(Icons.date_range, size: 16),
            label: Text(label, style: const TextStyle(fontSize: 12)),
            visualDensity: VisualDensity.compact,
            onDeleted: () => provider.clearDateFilter(),
          ),
        ],
      ),
    );
  }
}

class _EmojiFilterBar extends StatelessWidget {
  final DiaryProvider provider;
  const _EmojiFilterBar({required this.provider});

  @override
  Widget build(BuildContext context) {
    final hasAny = provider.allEntries.any((e) => DiaryProvider.moodEmojis.contains(e.emoji));
    if (!hasAny && provider.emojiFilter == null) return const SizedBox.shrink();
    return Container(
      height: 48,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          if (provider.emojiFilter != null)
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: ActionChip(
                label: const Text('✕'),
                onPressed: () => provider.setEmojiFilter(provider.emojiFilter),
                visualDensity: VisualDensity.compact,
              ),
            ),
          ...DiaryProvider.moodEmojis.where((e) => provider.allEntries.any((entry) => entry.emoji == e)).map((emoji) {
            final selected = provider.emojiFilter == emoji;
            return Padding(
              padding: const EdgeInsets.only(right: 4),
              child: ChoiceChip(
                label: Text(emoji, style: const TextStyle(fontSize: 18)),
                selected: selected,
                onSelected: (_) => provider.setEmojiFilter(emoji),
                visualDensity: VisualDensity.compact,
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _StatsHeader extends StatelessWidget {
  final DiaryProvider provider;
  const _StatsHeader({required this.provider});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          _StatChip(icon: Icons.local_fire_department, label: 'Racha: ${provider.currentStreak} días', color: Colors.orange),
          const SizedBox(width: 12),
          _StatChip(icon: Icons.auto_awesome, label: 'Nv. ${provider.level}', color: Colors.purple),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${provider.xp % 50}/${provider.xpForNextLevel} XP', style: theme.textTheme.bodySmall),
                const SizedBox(height: 2),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: (provider.xp % 50) / 50.0,
                    minHeight: 6,
                    backgroundColor: theme.colorScheme.surfaceContainerHighest,
                    valueColor: AlwaysStoppedAnimation(theme.colorScheme.primary),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  const _StatChip({required this.icon, required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: color.withAlpha(25), borderRadius: BorderRadius.circular(16)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 4),
          Text(label, style: TextStyle(fontSize: 12, color: color)),
        ],
      ),
    );
  }
}

class _EntryCard extends StatelessWidget {
  final DiaryEntry entry;
  const _EntryCard({required this.entry});

  @override
  Widget build(BuildContext context) {
    final provider = Provider.of<DiaryProvider>(context, listen: false);
    final theme = Theme.of(context);
    final isLocked = entry.isLocked;

    return Dismissible(
      key: ValueKey(entry.id),
      direction: DismissDirection.endToStart,
      confirmDismiss: (_) => _confirmDelete(context, provider),
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        color: Colors.red,
        child: const Icon(Icons.delete, color: Colors.white),
      ),
      child: Card(
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: ListTile(
          leading: Text(entry.emoji, style: const TextStyle(fontSize: 28)),
          title: Text(
            entry.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              decoration: isLocked ? TextDecoration.lineThrough : null,
              color: isLocked ? theme.colorScheme.onSurface.withAlpha(128) : null,
            ),
          ),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _formatDate(entry.date),
                style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurface.withAlpha(150)),
              ),
              if (entry.imageUrl != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Row(
                    children: [
                      Icon(Icons.image, size: 14, color: theme.colorScheme.primary),
                      const SizedBox(width: 4),
                      Text('1 foto', style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.primary)),
                    ],
                  ),
                ),
            ],
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                icon: const Icon(Icons.edit_outlined, size: 20),
                onPressed: () => _showEditDialog(context, provider),
                tooltip: 'Editar',
              ),
              IconButton(
                icon: Icon(entry.isFavorite ? Icons.favorite : Icons.favorite_border, color: entry.isFavorite ? Colors.red : null),
                onPressed: () => provider.toggleFavorite(entry.id),
              ),
            ],
          ),
          onTap: () => _showDetailDialog(context, entry),
        ),
      ),
    );
  }

  String _formatDate(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final entryDate = DateTime(date.year, date.month, date.day);
    final diff = today.difference(entryDate).inDays;
    if (diff == 0) return 'Hoy';
    if (diff == 1) return 'Ayer';
    if (diff < 7) return 'Hace $diff días';
    return '${date.day}/${date.month}/${date.year}';
  }

  Future<bool> _confirmDelete(BuildContext context, DiaryProvider provider) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('¿Eliminar entrada?'),
        content: Text('¿Estás seguro de eliminar "${entry.title}"?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.error),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await provider.deleteEntry(entry.id);
      return true;
    }
    return false;
  }

  void _showEditDialog(BuildContext context, DiaryProvider provider) {
    if (entry.isLocked) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No se puede editar una entrada bloqueada.')));
      return;
    }
    showDialog(context: context, builder: (context) => _EntryFormDialog(provider: provider, entry: entry));
  }

  void _showDetailDialog(BuildContext context, DiaryEntry entry) {
    if (entry.isLocked) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Esta entrada está bloqueada hasta la fecha de apertura.')));
      return;
    }
    final provider = Provider.of<DiaryProvider>(context, listen: false);
    showDialog<String>(context: context, builder: (ctx) => _EntryDetailDialog(entry: entry, provider: provider)).then((action) {
      if (!context.mounted) return;
      if (action == 'edit') {
        showDialog(context: context, builder: (ctx) => _EntryFormDialog(provider: provider, entry: entry));
      }
    });
  }
}

class _EmptyState extends StatelessWidget {
  final bool hasFilters;
  final VoidCallback onClearFilters;
  const _EmptyState({required this.hasFilters, required this.onClearFilters});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text('📖', style: TextStyle(fontSize: 64)),
            const SizedBox(height: 16),
            Text(hasFilters ? 'No hay entradas que coincidan' : 'Tu diario está vacío', style: theme.textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(
              hasFilters ? 'Intenta con otros filtros' : 'Toca el botón + para crear tu primera entrada',
              style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurface.withAlpha(150)),
            ),
            if (hasFilters) ...[
              const SizedBox(height: 16),
              FilledButton.tonalIcon(onPressed: onClearFilters, icon: const Icon(Icons.clear_all), label: const Text('Limpiar filtros')),
            ],
          ],
        ),
      ),
    );
  }
}

class _DiarySearchDelegate extends SearchDelegate<String?> {
  final DiaryProvider provider;
  _DiarySearchDelegate(this.provider);

  @override
  List<Widget>? buildActions(BuildContext context) {
    return [if (query.isNotEmpty) IconButton(icon: const Icon(Icons.clear), onPressed: () => query = '')];
  }

  @override
  Widget? buildLeading(BuildContext context) {
    return IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => close(context, null));
  }

  @override
  Widget buildResults(BuildContext context) {
    provider.setSearchQuery(query);
    close(context, null);
    return const SizedBox.shrink();
  }

  @override
  Widget buildSuggestions(BuildContext context) => const SizedBox.shrink();
}

class _EntryFormDialog extends StatefulWidget {
  final DiaryProvider provider;
  final DiaryEntry? entry;
  const _EntryFormDialog({required this.provider, this.entry});

  @override
  State<_EntryFormDialog> createState() => _EntryFormDialogState();
}

class _EntryFormDialogState extends State<_EntryFormDialog> {
  late final TextEditingController _titleController;
  late final TextEditingController _contentController;
  late String _selectedEmoji;
  bool _isDraft = false;
  File? _selectedImage;
  String? _existingImageUrl;
  bool _removeExistingImage = false;

  bool get _isEditing => widget.entry != null;

  @override
  void initState() {
    super.initState();
    final entry = widget.entry;
    _titleController = TextEditingController(text: entry?.title ?? '');
    _contentController = TextEditingController(text: entry?.content ?? '');
    _selectedEmoji = entry?.emoji ?? '✨';
    _existingImageUrl = entry?.imageUrl;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _contentController.dispose();
    super.dispose();
  }

  String? get _effectiveImageUrl {
    if (_removeExistingImage) return null;
    return _existingImageUrl;
  }

  Future<void> _pickImage() async {
    final file = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1024);
    if (file != null) {
      setState(() {
        _selectedImage = File(file.path);
        _removeExistingImage = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(_isEditing ? 'Editar entrada' : 'Nueva entrada'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Estado de ánimo', style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: DiaryProvider.moodEmojis.map((emoji) {
                final selected = emoji == _selectedEmoji;
                return ChoiceChip(
                  label: Text(emoji, style: const TextStyle(fontSize: 24)),
                  selected: selected,
                  onSelected: (_) => setState(() => _selectedEmoji = emoji),
                );
              }).toList(),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                OutlinedButton.icon(
                  icon: Icon(Icons.image, size: 18),
                  label: Text(_selectedImage != null ? 'Cambiar foto' : 'Añadir foto'),
                  onPressed: _pickImage,
                ),
                const SizedBox(width: 4),
                if (_selectedImage != null) ...[
                  Icon(Icons.check, size: 18, color: Colors.green),
                  const SizedBox(width: 4),
                  IconButton(
                    icon: const Icon(Icons.close, size: 18),
                    onPressed: () => setState(() => _selectedImage = null),
                    tooltip: 'Quitar foto seleccionada',
                  ),
                ],
                if (_existingImageUrl != null && !_removeExistingImage && _selectedImage == null) ...[
                  Icon(Icons.check, size: 18, color: Colors.blue),
                ],
              ],
            ),
            if (_selectedImage != null) ...[
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.file(_selectedImage!, height: 100, width: double.infinity, fit: BoxFit.cover),
              ),
            ] else if (_existingImageUrl != null && !_removeExistingImage) ...[
              const SizedBox(height: 8),
              Stack(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.network(
                      _existingImageUrl!, height: 100, width: double.infinity, fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                    ),
                  ),
                  Positioned(
                    top: 4, right: 4,
                    child: IconButton(
                      icon: const Icon(Icons.remove_circle, color: Colors.red, size: 24),
                      onPressed: () => setState(() => _removeExistingImage = true),
                      tooltip: 'Eliminar foto',
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 16),
            Row(
              children: [
                const Icon(Icons.spellcheck, size: 16),
                const SizedBox(width: 4),
                Text(
                  'Corrector ortográfico activado',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurface.withAlpha(120)),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _titleController,
              spellCheckConfiguration: const SpellCheckConfiguration(),
              decoration: const InputDecoration(labelText: 'Título', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _contentController,
              spellCheckConfiguration: const SpellCheckConfiguration(),
              decoration: const InputDecoration(labelText: 'Contenido', border: OutlineInputBorder()),
              maxLines: 5,
            ),
            const SizedBox(height: 12),
            if (!_isEditing) ...[
              const SizedBox(height: 12),
              SwitchListTile(
                title: const Text('Guardar como borrador'),
                value: _isDraft,
                onChanged: (v) => setState(() => _isDraft = v),
                contentPadding: EdgeInsets.zero,
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        FilledButton(onPressed: _save, child: Text(_isEditing ? 'Guardar cambios' : 'Guardar')),
      ],
    );
  }

  Future<void> _save() async {
    if (_titleController.text.trim().isEmpty) return;
    String? entryId;
    if (_isEditing) {
      entryId = widget.entry!.id;
      String? newImageUrl;
      if (_selectedImage != null) {
        newImageUrl = await _uploadImage(entryId);
      }
      final finalImageUrl = newImageUrl ?? (_removeExistingImage ? null : _existingImageUrl);
      widget.provider.updateEntry(
        entryId, _titleController.text.trim(), _contentController.text.trim(), _selectedEmoji,
        imageUrl: finalImageUrl,
      );
    } else {
      widget.provider.addEntry(
        _titleController.text.trim(), _contentController.text.trim(), _selectedEmoji,
        isDraft: _isDraft,
      );
      entryId = widget.provider.allEntries.firstOrNull?.id;
      if (_selectedImage != null && entryId != null) {
        await _uploadImage(entryId);
      }
    }
    if (mounted) Navigator.pop(context);
  }

  Future<String?> _uploadImage(String entryId) async {
    final provider = widget.provider;
    if (_selectedImage == null || !provider.authService.isSignedIn) return null;
    final url = await StorageService().uploadImage(entryId, _selectedImage!);
    return url;
  }
}

class _EntryDetailDialog extends StatelessWidget {
  final DiaryEntry entry;
  final DiaryProvider provider;
  const _EntryDetailDialog({required this.entry, required this.provider});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Dialog(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(entry.emoji, style: const TextStyle(fontSize: 40)),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(entry.title, style: theme.textTheme.titleLarge),
                      Text('${entry.date.day}/${entry.date.month}/${entry.date.year}', style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurface.withAlpha(150))),
                    ],
                  ),
                ),
                IconButton(icon: const Icon(Icons.edit_outlined), onPressed: () => Navigator.pop(context, 'edit'), tooltip: 'Editar'),
                IconButton(
                  icon: Icon(entry.isFavorite ? Icons.favorite : Icons.favorite_border, color: entry.isFavorite ? Colors.red : null),
                  onPressed: () { provider.toggleFavorite(entry.id); Navigator.pop(context); },
                ),
              ],
            ),
            if (entry.imageUrl != null) ...[
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.network(entry.imageUrl!, height: 200, width: double.infinity, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox.shrink()),
              ),
            ],
            const Divider(height: 24),
            Text(entry.content, style: theme.textTheme.bodyLarge),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                TextButton.icon(
                  icon: const Icon(Icons.delete_outline, size: 18),
                  label: const Text('Eliminar'),
                  onPressed: () => _confirmDeleteFromDetail(context),
                  style: TextButton.styleFrom(foregroundColor: theme.colorScheme.error),
                ),
                TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cerrar')),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmDeleteFromDetail(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('¿Eliminar entrada?'),
        content: Text('¿Estás seguro de eliminar "${entry.title}"?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.error),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      await provider.deleteEntry(entry.id);
      if (context.mounted) Navigator.pop(context);
    }
  }
}

class _ReminderDialog extends StatefulWidget {
  final bool enabled;
  final TimeOfDay? currentTime;
  const _ReminderDialog({required this.enabled, this.currentTime});

  @override
  State<_ReminderDialog> createState() => _ReminderDialogState();
}

class _ReminderDialogState extends State<_ReminderDialog> {
  late bool _enabled;
  late TimeOfDay _time;

  @override
  void initState() {
    super.initState();
    _enabled = widget.enabled;
    _time = widget.currentTime ?? const TimeOfDay(hour: 20, minute: 0);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Recordatorio diario'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SwitchListTile(
            title: const Text('Recordatorio activado'),
            subtitle: const Text('Recibe una notificación cada día'),
            value: _enabled,
            onChanged: (v) => setState(() => _enabled = v),
          ),
          if (_enabled) ...[
            const SizedBox(height: 8),
            ListTile(
              leading: const Icon(Icons.access_time),
              title: const Text('Hora del recordatorio'),
              trailing: Text(_time.format(context)),
              onTap: () async {
                final picked = await showTimePicker(context: context, initialTime: _time);
                if (picked != null) setState(() => _time = picked);
              },
            ),
          ],
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        FilledButton(
          onPressed: () {
            NotificationService.setEnabled(_enabled, time: _enabled ? _time : null);
            Navigator.pop(context);
          },
          child: const Text('Guardar'),
        ),
      ],
    );
  }
}
