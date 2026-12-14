/// A user's saved learning material. Serialized for both local storage and Firestore.
class VoiceDocument {
  final String id;
  final String title;
  final String text;
  final DateTime createdAt;
  final DateTime updatedAt;
  final bool favorite;
  final String source; // text, txt, pdf, image
  final String category;
  final int lastPosition; // The index of the last spoken character.

  const VoiceDocument({
    required this.id,
    required this.title,
    required this.text,
    required this.createdAt,
    DateTime? updatedAt,
    this.favorite = false,
    this.source = 'text',
    this.category = 'Ерөнхий',
    this.lastPosition = 0,
  }) : updatedAt = updatedAt ?? createdAt;

  VoiceDocument copyWith({
    String? title,
    String? text,
    bool? favorite,
    String? source,
    String? category,
    int? lastPosition,
    DateTime? updatedAt,
  }) => VoiceDocument(
    id: id,
    title: title ?? this.title,
    text: text ?? this.text,
    createdAt: createdAt,
    updatedAt: updatedAt ?? DateTime.now(),
    favorite: favorite ?? this.favorite,
    source: source ?? this.source,
    category: category ?? this.category,
    lastPosition: lastPosition ?? this.lastPosition,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'text': text,
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
    'favorite': favorite,
    'source': source,
    'category': category,
    'lastPosition': lastPosition,
  };

  factory VoiceDocument.fromJson(Map<String, dynamic> json) => VoiceDocument(
    id: json['id']?.toString() ?? '',
    title: json['title']?.toString() ?? 'Нэргүй бичвэр',
    text: json['text']?.toString() ?? '',
    createdAt: DateTime.tryParse(json['createdAt']?.toString() ?? '') ?? DateTime.now(),
    updatedAt: DateTime.tryParse(json['updatedAt']?.toString() ?? '') ??
        DateTime.tryParse(json['createdAt']?.toString() ?? '') ?? DateTime.now(),
    favorite: json['favorite'] == true,
    source: json['source']?.toString() ?? 'text',
    category: json['category']?.toString() ?? 'Ерөнхий',
    lastPosition: (json['lastPosition'] as num?)?.toInt() ?? 0,
  );
}
