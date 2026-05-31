import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/diary_entry.dart';

class FirestoreService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  String? get _uid => FirebaseAuth.instance.currentUser?.uid;

  CollectionReference<Map<String, dynamic>> get _entries =>
      _db.collection('users').doc(_uid).collection('entries');

  Future<void> saveEntry(DiaryEntry entry) async {
    if (_uid == null) return;
    await _entries.doc(entry.id).set(entry.toMap());
  }

  Future<void> deleteEntry(String id) async {
    if (_uid == null) return;
    await _entries.doc(id).delete();
  }

  Future<DiaryEntry?> getEntry(String id) async {
    if (_uid == null) return null;
    final doc = await _entries.doc(id).get();
    if (!doc.exists || doc.data() == null) return null;
    return DiaryEntry.fromMap(doc.data()!);
  }

  Future<void> updateEntry(DiaryEntry entry) async {
    if (_uid == null) return;
    await _entries.doc(entry.id).update(entry.toMap());
  }

  Future<List<DiaryEntry>> loadEntries() async {
    if (_uid == null) return [];
    final snapshot =
        await _entries.orderBy('date', descending: true).get();
    return snapshot.docs
        .map((doc) => DiaryEntry.fromMap(doc.data()))
        .toList();
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> entriesStream() {
    if (_uid == null) return const Stream.empty();
    return _entries.orderBy('date', descending: true).snapshots();
  }
}
