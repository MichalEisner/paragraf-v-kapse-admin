/// Reprezentuje přihlášeného a ověřeného administrátora aplikace.
class AdminUser {
  const AdminUser({
    required this.uid,
    required this.email,
    required this.verifiedByClaim,
    required this.verifiedByCollection,
    this.nickname,
    this.displayName,
    this.photoUrl,
  });

  final String uid;
  final String email;

  /// Vlastní přezdívka administrátora zobrazovaná v chatu u hlášení.
  final String? nickname;
  final String? displayName;
  final String? photoUrl;
  final bool verifiedByClaim;
  final bool verifiedByCollection;

  String get effectiveName {
    if (nickname != null && nickname!.trim().isNotEmpty) {
      return nickname!.trim();
    }
    if (displayName != null && displayName!.trim().isNotEmpty) {
      return displayName!.trim();
    }
    if (email.contains('@')) {
      return email.split('@').first;
    }
    return 'Administrátor';
  }

  AdminUser copyWith({
    String? nickname,
    String? displayName,
    String? photoUrl,
  }) {
    return AdminUser(
      uid: uid,
      email: email,
      verifiedByClaim: verifiedByClaim,
      verifiedByCollection: verifiedByCollection,
      nickname: nickname ?? this.nickname,
      displayName: displayName ?? this.displayName,
      photoUrl: photoUrl ?? this.photoUrl,
    );
  }
}
