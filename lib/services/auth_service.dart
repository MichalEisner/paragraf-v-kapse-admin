import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../models/admin_user.dart';

/// Výjimka při přihlášení nebo nedostatečných administrátorských právech.
class AdminAuthException implements Exception {
  const AdminAuthException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Abstrakce pro autentizaci a ověření administrátorské role.
abstract class AuthService {
  Stream<AdminUser?> watchAuthState();
  Future<AdminUser?> getCurrentAdmin();
  Future<AdminUser> signInWithEmailAndPassword({
    required String email,
    required String password,
  });
  Future<AdminUser> signInWithGoogle();
  Future<void> updateNickname(String nickname);
  Future<void> refreshSessionToken();
  Future<void> signOut();
}

/// Produkční implementace nad Firebase Auth, Google Sign-In a kolekcí `admins/{uid}`.
class FirebaseAdminAuthService implements AuthService {
  FirebaseAdminAuthService({
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
    GoogleSignIn? googleSignIn,
  })  : _auth = auth ?? FirebaseAuth.instance,
        _firestore = firestore ?? FirebaseFirestore.instance,
        _googleSignIn = googleSignIn ?? GoogleSignIn(scopes: const ['email']);

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;
  final GoogleSignIn _googleSignIn;

  @override
  Stream<AdminUser?> watchAuthState() {
    return _auth.authStateChanges().asyncMap((user) async {
      if (user == null) return null;
      try {
        return await _verifyAndBuildAdmin(user);
      } on AdminAuthException {
        await _safeSignOutAll();
        return null;
      }
    });
  }

  @override
  Future<AdminUser?> getCurrentAdmin() async {
    final user = _auth.currentUser;
    if (user == null) return null;
    try {
      return await _verifyAndBuildAdmin(user);
    } on AdminAuthException {
      await _safeSignOutAll();
      return null;
    }
  }

  @override
  Future<AdminUser> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    try {
      final cred = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = cred.user;
      if (user == null) {
        throw const AdminAuthException('Přihlášení se nezdařilo.');
      }
      return await _verifyAndBuildAdmin(user, forceRefreshToken: true);
    } on FirebaseAuthException catch (e) {
      throw AdminAuthException(_mapFirebaseAuthError(e.code));
    }
  }

  @override
  Future<AdminUser> signInWithGoogle() async {
    try {
      final account = await _googleSignIn.signIn();
      if (account == null) {
        throw const AdminAuthException('Přihlášení přes Google bylo zrušeno.');
      }
      final googleAuth = await account.authentication;
      if (googleAuth.idToken == null && googleAuth.accessToken == null) {
        throw const AdminAuthException(
          'Nepodařilo se získat ověřovací token od Google.',
        );
      }

      final credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );
      final userCred = await _auth.signInWithCredential(credential);
      final user = userCred.user;
      if (user == null) {
        throw const AdminAuthException('Přihlášení přes Google se nezdařilo.');
      }
      return await _verifyAndBuildAdmin(user, forceRefreshToken: true);
    } on AdminAuthException {
      await _safeSignOutAll();
      rethrow;
    } on FirebaseAuthException catch (e) {
      await _safeSignOutAll();
      throw AdminAuthException(_mapFirebaseAuthError(e.code));
    } catch (e) {
      await _safeSignOutAll();
      throw AdminAuthException('Chyba při Google přihlášení: $e');
    }
  }

  Future<AdminUser> _verifyAndBuildAdmin(
    User user, {
    bool forceRefreshToken = false,
  }) async {
    final tokenResult = await user.getIdTokenResult(forceRefreshToken);
    final hasClaim = tokenResult.claims?['admin'] == true;

    bool hasAdminDoc = false;
    String? savedNickname;
    try {
      final adminSnap =
          await _firestore.collection('admins').doc(user.uid).get();
      if (adminSnap.exists) {
        final data = adminSnap.data();
        final isActive = data == null || data['active'] != false;
        hasAdminDoc = isActive;
        final rawNick = data?['nickname'] as String?;
        if (rawNick != null && rawNick.trim().isNotEmpty) {
          savedNickname = rawNick.trim();
        }
      }
    } on FirebaseException {
      // Pokud pravidla zamítnou čtení admins/{uid} neautorizovanému účtu,
      // rozhoduje výsledek Custom Claim.
      hasAdminDoc = false;
    }

    if (!hasClaim && !hasAdminDoc) {
      await _safeSignOutAll();
      throw const AdminAuthException(
        'Tento účet nemá administrátorská oprávnění (chybí claim admin nebo záznam v admins).',
      );
    }

    return AdminUser(
      uid: user.uid,
      email: user.email ?? '',
      nickname: savedNickname,
      displayName: user.displayName,
      photoUrl: user.photoURL,
      verifiedByClaim: hasClaim,
      verifiedByCollection: hasAdminDoc,
    );
  }

  @override
  Future<void> updateNickname(String nickname) async {
    final trimmed = nickname.trim();
    if (trimmed.isEmpty) {
      throw const AdminAuthException('Přezdívka nesmí být prázdná.');
    }
    final user = _auth.currentUser;
    if (user == null) {
      throw const AdminAuthException('Nejste přihlášen.');
    }

    await _firestore.collection('admins').doc(user.uid).set(
      {
        'nickname': trimmed,
        'updatedAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );

    try {
      await user.updateDisplayName(trimmed);
    } catch (_) {
      // Hlavní úložiště přezdívky je `admins/{uid}`.
    }
  }

  @override
  Future<void> refreshSessionToken() async {
    try {
      await _auth.currentUser?.getIdToken(true);
    } catch (_) {}
  }

  @override
  Future<void> signOut() async {
    await _safeSignOutAll();
  }

  Future<void> _safeSignOutAll() async {
    try {
      await _auth.signOut();
    } catch (_) {}
    try {
      if (await _googleSignIn.isSignedIn()) {
        await _googleSignIn.signOut();
      }
    } catch (_) {}
  }

  String _mapFirebaseAuthError(String code) {
    switch (code) {
      case 'invalid-email':
        return 'E-mailová adresa nemá platný formát.';
      case 'user-disabled':
        return 'Tento uživatelský účet byl deaktivován.';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'Neplatný e-mail nebo heslo.';
      case 'too-many-requests':
        return 'Příliš mnoho neúspěšných pokusů. Zkuste to prosím později.';
      case 'network-request-failed':
        return 'Chyba připojení k síti. Zkontrolujte internet.';
      case 'account-exists-with-different-credential':
        return 'Účet s tímto e-mailem už existuje pod jinou metodou přihlášení.';
      default:
        return 'Přihlášení se nezdařilo ($code).';
    }
  }
}
