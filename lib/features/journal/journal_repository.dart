import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../auth/auth_repository.dart';
import 'journal_entry.dart';

class JournalRepository {
  JournalRepository(this._db, this.uid);

  final FirebaseFirestore _db;
  final String uid;

  CollectionReference<Map<String, dynamic>> get _entries =>
      _db.collection('users').doc(uid).collection('diary_entries');

  /// Newest first.
  Stream<List<JournalEntry>> watchEntries({int limit = 200}) {
    return _entries
        .orderBy('date', descending: true)
        .limit(limit)
        .snapshots()
        .map((snap) => [for (final doc in snap.docs) JournalEntry.fromMap(doc.id, doc.data())]);
  }

  Stream<JournalEntry?> watchEntry(String id) {
    return _entries.doc(id).snapshots().map((doc) {
      final data = doc.data();
      return data == null ? null : JournalEntry.fromMap(doc.id, data);
    });
  }

  Future<void> add({required String text, required Mood mood, required DateTime date}) {
    final doc = _entries.doc();
    return doc.set(JournalEntry(id: doc.id, text: text.trim(), mood: mood, date: date).toMap());
  }

  Future<void> update(JournalEntry entry) => _entries.doc(entry.id).set(entry.toMap());

  Future<void> delete(String id) => _entries.doc(id).delete();
}

final journalRepositoryProvider = Provider<JournalRepository>(
  (ref) => JournalRepository(ref.watch(firestoreProvider), requireUid(ref)),
);

final journalEntriesProvider = StreamProvider<List<JournalEntry>>(
  (ref) => ref.watch(journalRepositoryProvider).watchEntries(),
);

final journalEntryProvider = StreamProvider.family<JournalEntry?, String>(
  (ref, id) => ref.watch(journalRepositoryProvider).watchEntry(id),
);
