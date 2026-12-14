import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

/// Firebase is optional until flutterfire configure has been run.
/// Guest mode keeps the app usable without pretending that cloud auth works.
class AuthService extends ChangeNotifier {
  FirebaseAuth? _auth;
  StreamSubscription<User?>? _sub;
  User? user;
  bool configured = false;
  bool busy = false;
  String? error;

  Future<void> initialize() async {
    try {
      await Firebase.initializeApp();
      _auth = FirebaseAuth.instance;
      configured = true;
      user = _auth!.currentUser;
      _sub = _auth!.authStateChanges().listen((u) {
        user = u;
        notifyListeners();
      });
    } catch (e) {
      configured = false;
      error = 'Firebase тохируулаагүй байна. Зочин горимоор ашиглаж болно.';
      debugPrint('Firebase initialization: $e');
    }
    notifyListeners();
  }

  Future<bool> register(String name, String email, String password) async {
    if (_auth == null) return false;
    busy = true; error = null; notifyListeners();
    try {
      final credential = await _auth!.createUserWithEmailAndPassword(
        email: email.trim(), password: password);
      await credential.user?.updateDisplayName(name.trim());
      await credential.user?.reload();
      user = _auth!.currentUser;
      return true;
    } on FirebaseAuthException catch (e) {
      error = _friendlyError(e);
      return false;
    } catch (_) {
      error = 'Бүртгэл үүсгэхэд алдаа гарлаа.';
      return false;
    } finally { busy = false; notifyListeners(); }
  }

  Future<bool> signIn(String email, String password) async {
    if (_auth == null) return false;
    busy = true; error = null; notifyListeners();
    try {
      final credential = await _auth!.signInWithEmailAndPassword(
        email: email.trim(), password: password);
      user = credential.user;
      return true;
    } on FirebaseAuthException catch (e) {
      error = _friendlyError(e); return false;
    } catch (_) {
      error = 'Нэвтрэхэд алдаа гарлаа.'; return false;
    } finally { busy = false; notifyListeners(); }
  }

  Future<bool> sendPasswordReset(String email) async {
    if (_auth == null) return false;
    busy = true; error = null; notifyListeners();
    try {
      await _auth!.sendPasswordResetEmail(email: email.trim());
      return true;
    } on FirebaseAuthException catch (e) {
      error = _friendlyError(e); return false;
    } finally { busy = false; notifyListeners(); }
  }

  Future<void> signOut() async {
    await _auth?.signOut();
    user = null;
    notifyListeners();
  }

  String _friendlyError(FirebaseAuthException error) => switch (error.code) {
    'email-already-in-use' => 'Энэ имэйл хаяг бүртгэлтэй байна.',
    'invalid-email' => 'Имэйл хаягийн формат буруу байна.',
    'weak-password' => 'Нууц үг хэт богино байна.',
    'wrong-password' || 'invalid-credential' || 'user-not-found' => 'Имэйл эсвэл нууц үг буруу байна.',
    'network-request-failed' => 'Интернэт холболтоо шалгана уу.',
    _ => error.message ?? 'Нэвтрэлт амжилтгүй.',
  };

  @override void dispose() { _sub?.cancel(); super.dispose(); }
}
