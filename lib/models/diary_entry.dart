class DiaryEntry {
  final String id;
  final String title;
  final String content;
  final DateTime date;
  final String emoji;
  final bool isFavorite;
  final DateTime? unlockDate;
  final bool isDraft;
  final String? imageUrl;
  final DateTime lastModified;

  DiaryEntry({
    required this.id,
    required this.title,
    required this.content,
    required this.date,
    required this.emoji,
    this.isFavorite = false,
    this.unlockDate,
    this.isDraft = false,
    this.imageUrl,
    DateTime? lastModified,
  }) : lastModified = lastModified ?? DateTime.now();

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'content': content,
      'date': date.toIso8601String(),
      'emoji': emoji,
      'isFavorite': isFavorite,
      'unlockDate': unlockDate?.toIso8601String(),
      'isDraft': isDraft,
      'imageUrl': imageUrl,
      'lastModified': lastModified.toIso8601String(),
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
      isDraft: map['isDraft'] ?? false,
      imageUrl: map['imageUrl'],
      lastModified: map['lastModified'] != null
          ? DateTime.parse(map['lastModified'])
          : DateTime.parse(map['date']),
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
    bool? isDraft,
    String? imageUrl,
    DateTime? lastModified,
  }) {
    return DiaryEntry(
      id: id,
      title: title ?? this.title,
      content: content ?? this.content,
      date: date,
      emoji: emoji ?? this.emoji,
      isFavorite: isFavorite ?? this.isFavorite,
      unlockDate: unlockDate ?? this.unlockDate,
      isDraft: isDraft ?? this.isDraft,
      imageUrl: imageUrl ?? this.imageUrl,
      lastModified: lastModified ?? this.lastModified,
    );
  }
}
