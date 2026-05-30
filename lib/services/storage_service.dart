import 'dart:io';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';

class StorageService {
  final FirebaseStorage _storage = FirebaseStorage.instance;

  String? get _uid => FirebaseAuth.instance.currentUser?.uid;

  Future<String?> uploadImage(String entryId, File imageFile) async {
    if (_uid == null) return null;
    try {
      final ref = _storage.ref('users/$_uid/entries/$entryId.jpg');
      await ref.putFile(imageFile);
      return await ref.getDownloadURL();
    } catch (e) {
      return null;
    }
  }

  Future<void> deleteImage(String entryId) async {
    if (_uid == null) return;
    try {
      await _storage.ref('users/$_uid/entries/$entryId.jpg').delete();
    } catch (_) {}
  }
}
