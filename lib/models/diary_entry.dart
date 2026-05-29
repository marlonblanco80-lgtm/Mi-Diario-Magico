class DiaryEntry {
  final String id;
  final String title;
  final String content;
  final DateTime date;
  final String emoji;
  final bool isFavorite;
  final DateTime? unlockDate;
  final List<String> tags;
  final bool isDraft;

  DiaryEntry({
    required this.id,
    required this.title,
    required this.content,
    required this.date,
    required this.emoji,
    this.isFavorite = false,
    this.unlockDate,
    this.tags = const [],
    this.isDraft = false,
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
      'tags': tags,
      'isDraft': isDraft,
    };
  }

  Map<String, dynamic> toJson() => toMap();

  factory DiaryEntry.fromMap(Map<String, dynamic> map) {
    return DiaryEntry(
      id: map['id'],
      title: map['title'],
      content: map['content'],
      date: DateTime.parse(map['date']),
      emoji: map['emoji'] ?? '✨',
      isFavorite: map['isFavorite'] ?? false,
      unlockDate: map['unlockDate'] != null
          ? DateTime.parse(map['unlockDate'])
          : null,
      tags: List<String>.from(map['tags'] ?? []),
      isDraft: map['isDraft'] ?? false,
    );
  }

  bool get isLocked =>
      unlockDate != null && unlockDate!.isAfter(DateTime.now());

  DiaryEntry copyWith({
    String? title,
    String? content,
    String? emoji,
    bool? isFavorite,
    DateTime? unlockDate,
    List<String>? tags,
    bool? isDraft,
  }) {
    return DiaryEntry(
      id: id,
      title: title ?? this.title,
      content: content ?? this.content,
      date: date,
      emoji: emoji ?? this.emoji,
      isFavorite: isFavorite ?? this.isFavorite,
      unlockDate: unlockDate ?? this.unlockDate,
      tags: tags ?? this.tags,
      isDraft: isDraft ?? this.isDraft,
    );
  }
}
