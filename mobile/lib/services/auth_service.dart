import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// Giriş kullanıcı adı + şifre ile yapılır.
/// Firebase Auth e-posta istediği için kullanıcı adı arka planda
/// `<kullaniciadi>@kombin.app` biçiminde sahte bir e-postaya çevrilir.
/// Firebase aynı e-postaya ikinci hesap açtırmadığı için kullanıcı adları
/// otomatik olarak benzersiz olur.
class AuthService {
  final _auth = FirebaseAuth.instance;
  final _db = FirebaseFirestore.instance;

  /// Sadece küçük harf (a-z), rakam, nokta ve alt çizgi; 3-20 karakter.
  static final usernamePattern = RegExp(r'^[a-z0-9._]{3,20}$');
  static const _domain = 'kombin.app';

  static String emailFor(String username) => '$username@$_domain';

  Stream<User?> get userChanges => _auth.authStateChanges();
  User? get currentUser => _auth.currentUser;

  Future<void> signIn(String username, String password) =>
      _auth.signInWithEmailAndPassword(
          email: emailFor(username), password: password);

  Future<void> register(String username, String password) async {
    final cred = await _auth.createUserWithEmailAndPassword(
        email: emailFor(username), password: password);
    await cred.user!.updateDisplayName(username);
    await _db.collection('users').doc(cred.user!.uid).set({
      'username': username,
      'photoBase64': null, // base64 profil fotoğrafı
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  /// Kullanıcı belgesini canlı izler (profil fotoğrafı için).
  Stream<Map<String, dynamic>?> profile(String uid) =>
      _db.collection('users').doc(uid).snapshots().map((d) => d.data());

  /// Profil fotoğrafını (küçültülmüş, base64) kaydeder.
  Future<void> setProfilePhoto(Uint8List bytes) =>
      _db.collection('users').doc(_auth.currentUser!.uid).set(
          {'photoBase64': base64Encode(bytes)}, SetOptions(merge: true));

  static const maxBioLength = 150;

  /// Profil biyografisini kaydeder (users/{uid}.bio).
  Future<void> setBio(String bio) {
    var text = bio.trim();
    if (text.length > maxBioLength) text = text.substring(0, maxBioLength);
    return _db
        .collection('users')
        .doc(_auth.currentUser!.uid)
        .set({'bio': text}, SetOptions(merge: true));
  }

  Future<void> signOut() => _auth.signOut();
}
