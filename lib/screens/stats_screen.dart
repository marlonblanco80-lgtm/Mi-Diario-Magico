import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/diary_provider.dart';

class StatsScreen extends StatelessWidget {
  const StatsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Consumer<DiaryProvider>(
      builder: (context, provider, _) {
        final stats = provider.moodStats;
        final total = stats.values.fold(0, (a, b) => a + b);
        return Scaffold(
          appBar: AppBar(title: const Text('Estadísticas')),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _SectionCard(
                title: 'Tu diario en números',
                children: [
                  _StatRow(icon: Icons.auto_awesome, label: 'Nivel', value: '${provider.level}'),
                  _StatRow(icon: Icons.local_fire_department, label: 'Racha actual', value: '${provider.currentStreak} días'),
                  _StatRow(icon: Icons.book, label: 'Entradas', value: '${provider.entriesCount}'),
                  _StatRow(icon: Icons.favorite, label: 'Favoritas', value: '${_countFavorites(provider)}'),
                  _StatRow(icon: Icons.star, label: 'XP total', value: '${provider.xp}'),
                ],
              ),
              const SizedBox(height: 16),
              _SectionCard(
                title: 'Estados de ánimo',
                children: stats.entries.isEmpty
                    ? [const Padding(padding: EdgeInsets.all(16), child: Text('Aún no hay datos.'))]
                    : stats.entries.map((e) {
                        final pct = total > 0 ? (e.value / total * 100).toStringAsFixed(0) : '0';
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(
                            children: [
                              Text(e.key, style: const TextStyle(fontSize: 24)),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text('${e.value} vez${e.value == 1 ? '' : 'es'}'),
                                        Text('$pct%', style: theme.textTheme.bodySmall),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(4),
                                      child: LinearProgressIndicator(
                                        value: total > 0 ? e.value / total : 0,
                                        minHeight: 8,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        );
                      }).toList(),
              ),
              const SizedBox(height: 16),
              _SectionCard(
                title: 'Logros',
                children: [
                  ...DiaryProvider.achievements.entries.map((a) {
                    final unlocked = provider.unlockedAchievements.contains(a.key);
                    return Opacity(
                      opacity: unlocked ? 1 : 0.5,
                      child: ListTile(
                      leading: Text(a.value['emoji'] as String, style: TextStyle(fontSize: 28, color: unlocked ? null : Colors.transparent)),
                      title: Text(a.value['title'] as String),
                      subtitle: Text(a.value['desc'] as String),
                      trailing: unlocked
                          ? Icon(Icons.check_circle, color: theme.colorScheme.primary)
                          : Icon(Icons.lock_outline, color: theme.colorScheme.onSurface.withAlpha(80)),
                    ));
                  }),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  int _countFavorites(DiaryProvider p) => p.allEntries.where((e) => e.isFavorite).length;
}

class _SectionCard extends StatelessWidget {
  final String title;
  final List<Widget> children;
  const _SectionCard({required this.title, required this.children});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Text(title, style: Theme.of(context).textTheme.titleMedium),
          ),
          ...children,
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

class _StatRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  const _StatRow({required this.icon, required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon),
      title: Text(label),
      trailing: Text(value, style: Theme.of(context).textTheme.titleMedium),
    );
  }
}
