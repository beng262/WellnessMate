import 'package:cloud_firestore/cloud_firestore.dart';

/// How the day felt, shown with the hand-drawn faces in `images/emojis/`.
enum Mood {
  loving('Full of love'),
  happy('Happy'),
  neutral('Okay'),
  sad('Low'),
  crying('Really hard');

  const Mood(this.label);

  final String label;

  String get asset => 'images/emojis/$name.png';

  static Mood fromStored(String? value) {
    if (value == null) return Mood.neutral;
    // The first version stored the image path, e.g. images/emojis/happy.png.
    final name = value.split('/').last.replaceAll('.png', '');
    for (final mood in values) {
      if (mood.name == name) return mood;
    }
    return Mood.neutral;
  }
}

/// Stored at `users/{uid}/diary_entries/{id}`.
class JournalEntry {
  const JournalEntry({required this.id, required this.text, required this.mood, required this.date});

  static const maxLength = 5000;

  final String id;
  final String text;
  final Mood mood;
  final DateTime date;

  factory JournalEntry.fromMap(String id, Map<String, dynamic> data) {
    final date = data['date'];
    return JournalEntry(
      id: id,
      text: data['text'] as String? ?? '',
      mood: Mood.fromStored((data['mood'] ?? data['emoji']) as String?),
      date: date is Timestamp ? date.toDate() : DateTime.fromMillisecondsSinceEpoch(0),
    );
  }

  Map<String, dynamic> toMap() => {
    'text': text,
    'mood': mood.name,
    'date': Timestamp.fromDate(date),
  };
}
