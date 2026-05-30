import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/diary_entry.dart';
import '../providers/diary_provider.dart';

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
              IconButton(
                icon: Icon(
                  provider.searchQuery.isEmpty
                      ? Icons.search
                      : Icons.search_off,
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
                  provider.showOnlyFavorites
                      ? Icons.favorite
                      : Icons.favorite_border,
                  color: provider.showOnlyFavorites ? Colors.red : null,
                ),
                onPressed: () => provider.toggleShowOnlyFavorites(),
                tooltip: 'Solo favoritos',
              ),
              PopupMenuButton<SortMode>(
                initialValue: provider.sortMode,
                onSelected: (mode) => provider.setSortMode(mode),
                icon: const Icon(Icons.sort),
                itemBuilder: (context) => [
                  const PopupMenuItem(
                    value: SortMode.newest,
                    child: Text('Más recientes'),
                  ),
                  const PopupMenuItem(
                    value: SortMode.oldest,
                    child: Text('Más antiguos'),
                  ),
                  const PopupMenuItem(
                    value: SortMode.alphabetical,
                    child: Text('Alfabético'),
                  ),
                  const PopupMenuItem(
                    value: SortMode.favoritesFirst,
                    child: Text('Favoritos primero'),
                  ),
                ],
              ),
              IconButton(
                icon: Icon(
                  provider.themeMode == ThemeMode.dark
                      ? Icons.light_mode
                      : Icons.dark_mode,
                ),
                onPressed: () => provider.toggleTheme(),
                tooltip: 'Cambiar tema',
              ),
            ],
          ),
          body: provider.entries.isEmpty
              ? _EmptyState(
                  hasFilters: provider.searchQuery.isNotEmpty ||
                      provider.showOnlyFavorites,
                  onClearFilters: () {
                    provider.setSearchQuery('');
                    if (provider.showOnlyFavorites) {
                      provider.toggleShowOnlyFavorites();
                    }
                  },
                )
              : Column(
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
    showSearch(
      context: context,
      delegate: _DiarySearchDelegate(provider),
    );
  }

  void _showFormDialog(BuildContext context, DiaryProvider provider,
      {DiaryEntry? entry}) {
    showDialog(
      context: context,
      builder: (context) => _EntryFormDialog(
        provider: provider,
        entry: entry,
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
          _StatChip(
            icon: Icons.local_fire_department,
            label: 'Racha: ${provider.currentStreak} días',
            color: Colors.orange,
          ),
          const SizedBox(width: 12),
          _StatChip(
            icon: Icons.auto_awesome,
            label: 'Nv. ${provider.level}',
            color: Colors.purple,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${provider.xp % 50}/${provider.xpForNextLevel} XP',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 2),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: (provider.xp % 50) / 50.0,
                    minHeight: 6,
                    backgroundColor: theme.colorScheme.surfaceContainerHighest,
                    valueColor: AlwaysStoppedAnimation(
                      theme.colorScheme.primary,
                    ),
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

  const _StatChip({
    required this.icon,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withAlpha(25),
        borderRadius: BorderRadius.circular(16),
      ),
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
              color: isLocked
                  ? theme.colorScheme.onSurface.withAlpha(128)
                  : null,
            ),
          ),
          subtitle: Text(
            _formatDate(entry.date),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurface.withAlpha(150),
            ),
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
                icon: Icon(
                  entry.isFavorite ? Icons.favorite : Icons.favorite_border,
                  color: entry.isFavorite ? Colors.red : null,
                ),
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

  Future<bool> _confirmDelete(
      BuildContext context, DiaryProvider provider) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('¿Eliminar entrada?'),
        content: Text('¿Estás seguro de eliminar "${entry.title}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      provider.deleteEntry(entry.id);
      return true;
    }
    return false;
  }

  void _showEditDialog(BuildContext context, DiaryProvider provider) {
    if (entry.isLocked) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
              'No se puede editar una entrada bloqueada.'),
        ),
      );
      return;
    }
    showDialog(
      context: context,
      builder: (context) => _EntryFormDialog(
        provider: provider,
        entry: entry,
      ),
    );
  }

  void _showDetailDialog(BuildContext context, DiaryEntry entry) {
    if (entry.isLocked) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
              'Esta entrada está bloqueada hasta la fecha de apertura.'),
        ),
      );
      return;
    }
    final provider = Provider.of<DiaryProvider>(context, listen: false);
    showDialog<String>(
      context: context,
      builder: (ctx) =>
          _EntryDetailDialog(entry: entry, provider: provider),
    ).then((action) {
      if (!context.mounted) return;
      if (action == 'edit') {
        showDialog(
          context: context,
          builder: (ctx) => _EntryFormDialog(
            provider: provider,
            entry: entry,
          ),
        );
      }
    });
  }
}

class _EmptyState extends StatelessWidget {
  final bool hasFilters;
  final VoidCallback onClearFilters;

  const _EmptyState({
    required this.hasFilters,
    required this.onClearFilters,
  });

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
            Text(
              hasFilters
                  ? 'No hay entradas que coincidan'
                  : 'Tu diario está vacío',
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(
              hasFilters
                  ? 'Intenta con otros filtros'
                  : 'Toca el botón + para crear tu primera entrada',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurface.withAlpha(150),
              ),
            ),
            if (hasFilters) ...[
              const SizedBox(height: 16),
              FilledButton.tonalIcon(
                onPressed: onClearFilters,
                icon: const Icon(Icons.clear_all),
                label: const Text('Limpiar filtros'),
              ),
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
    return [
      if (query.isNotEmpty)
        IconButton(
          icon: const Icon(Icons.clear),
          onPressed: () => query = '',
        ),
    ];
  }

  @override
  Widget? buildLeading(BuildContext context) {
    return IconButton(
      icon: const Icon(Icons.arrow_back),
      onPressed: () => close(context, null),
    );
  }

  @override
  Widget buildResults(BuildContext context) {
    provider.setSearchQuery(query);
    close(context, null);
    return const SizedBox.shrink();
  }

  @override
  Widget buildSuggestions(BuildContext context) {
    return const SizedBox.shrink();
  }
}

class _EntryFormDialog extends StatefulWidget {
  final DiaryProvider provider;
  final DiaryEntry? entry;

  const _EntryFormDialog({
    required this.provider,
    this.entry,
  });

  @override
  State<_EntryFormDialog> createState() => _EntryFormDialogState();
}

class _EntryFormDialogState extends State<_EntryFormDialog> {
  late final TextEditingController _titleController;
  late final TextEditingController _contentController;
  late String _selectedEmoji;
  bool _isDraft = false;

  static const _emojis = [
    '✨', '😊', '😢', '😡', '🎉', '🥰', '😴', '🤔',
    '🌟', '💪', '🎂', '🏆', '📚', '🎵', '🌈', '🌙',
  ];

  bool get _isEditing => widget.entry != null;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.entry?.title ?? '');
    _contentController =
        TextEditingController(text: widget.entry?.content ?? '');
    _selectedEmoji = widget.entry?.emoji ?? '✨';
  }

  @override
  void dispose() {
    _titleController.dispose();
    _contentController.dispose();
    super.dispose();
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
            Text('Estado de ánimo',
                style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: _emojis.map((emoji) {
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
                const Icon(Icons.spellcheck, size: 16),
                const SizedBox(width: 4),
                Text(
                  'Corrector ortográfico activado',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context)
                            .colorScheme
                            .onSurface
                            .withAlpha(120),
                      ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _titleController,
              spellCheckConfiguration: const SpellCheckConfiguration(),
              decoration: const InputDecoration(
                labelText: 'Título',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _contentController,
              spellCheckConfiguration: const SpellCheckConfiguration(),
              decoration: const InputDecoration(
                labelText: 'Contenido',
                border: OutlineInputBorder(),
              ),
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
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _save,
          child: Text(_isEditing ? 'Guardar cambios' : 'Guardar'),
        ),
      ],
    );
  }

  void _save() {
    if (_titleController.text.trim().isEmpty) return;

    if (_isEditing) {
      widget.provider.updateEntry(
        widget.entry!.id,
        _titleController.text.trim(),
        _contentController.text.trim(),
        _selectedEmoji,
      );
    } else {
      widget.provider.addEntry(
        _titleController.text.trim(),
        _contentController.text.trim(),
        _selectedEmoji,
        isDraft: _isDraft,
      );
    }
    Navigator.pop(context);
  }
}

class _EntryDetailDialog extends StatelessWidget {
  final DiaryEntry entry;
  final DiaryProvider provider;

  const _EntryDetailDialog({
    required this.entry,
    required this.provider,
  });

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
                      Text(
                        entry.title,
                        style: theme.textTheme.titleLarge,
                      ),
                      Text(
                        '${entry.date.day}/${entry.date.month}/${entry.date.year}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurface.withAlpha(150),
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: () => Navigator.pop(context, 'edit'),
                  tooltip: 'Editar',
                ),
                IconButton(
                  icon: Icon(
                    entry.isFavorite ? Icons.favorite : Icons.favorite_border,
                    color: entry.isFavorite ? Colors.red : null,
                  ),
                  onPressed: () {
                    provider.toggleFavorite(entry.id);
                    Navigator.pop(context);
                  },
                ),
              ],
            ),
            const Divider(height: 24),
            Text(
              entry.content,
              style: theme.textTheme.bodyLarge,
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                TextButton.icon(
                  icon: const Icon(Icons.delete_outline, size: 18),
                  label: const Text('Eliminar'),
                  onPressed: () => _confirmDeleteFromDetail(context),
                  style: TextButton.styleFrom(
                    foregroundColor: theme.colorScheme.error,
                  ),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cerrar'),
                ),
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
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      provider.deleteEntry(entry.id);
      Navigator.pop(context);
    }
  }
}
