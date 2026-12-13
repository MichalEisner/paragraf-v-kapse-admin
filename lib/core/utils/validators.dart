/// Validátory formulářů a URL pro administrátorskou aplikaci.
class AppValidators {
  AppValidators._();

  static String? requiredText(String? value, {String label = 'Toto pole'}) {
    if (value == null || value.trim().isEmpty) {
      return '$label je povinné.';
    }
    return null;
  }

  static String? email(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Zadejte e-mailovou adresu.';
    }
    final regex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
    if (!regex.hasMatch(value.trim())) {
      return 'Zadejte platný formát e-mailu.';
    }
    return null;
  }

  static String? password(String? value) {
    if (value == null || value.isEmpty) {
      return 'Zadejte heslo.';
    }
    if (value.length < 6) {
      return 'Heslo musí mít alespoň 6 znaků.';
    }
    return null;
  }

  static String? slugId(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Zadejte ID dokumentu (např. misto_vykonu).';
    }
    final regex = RegExp(r'^[a-z0-9_]+$');
    if (!regex.hasMatch(value.trim())) {
      return 'ID může obsahovat jen malá písmena, číslice a podtržítko.';
    }
    return null;
  }

  /// Validuje nepovinnou nebo povinnou HTTPS URL adresu.
  static String? optionalHttpUrl(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    final uri = Uri.tryParse(value.trim());
    if (uri == null || !uri.hasScheme || (uri.scheme != 'https' && uri.scheme != 'http') || uri.host.isEmpty) {
      return 'Zadejte platnou URL adresu (https://...).';
    }
    return null;
  }

  /// Převede český název na platný Firestore slug (např. „Dovolená u DPP“ -> `dovolena_u_dpp`).
  static String generateSlug(String input) {
    const diacritics = <String, String>{
      'á': 'a',
      'č': 'c',
      'ď': 'd',
      'é': 'e',
      'ě': 'e',
      'í': 'i',
      'ň': 'n',
      'ó': 'o',
      'ř': 'r',
      'š': 's',
      'ť': 't',
      'ú': 'u',
      'ů': 'u',
      'ý': 'y',
      'ž': 'z',
    };

    final lower = input.toLowerCase();
    final buffer = StringBuffer();
    for (final rune in lower.runes) {
      final ch = String.fromCharCode(rune);
      buffer.write(diacritics[ch] ?? ch);
    }

    return buffer
        .toString()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
  }

  /// Validuje YouTube URL (podporuje youtube.com, youtu.be, watch, shorts i kanál).
  static String? optionalYoutubeUrl(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    final baseError = optionalHttpUrl(value);
    if (baseError != null) return baseError;
    final uri = Uri.tryParse(value.trim());
    final host = uri?.host.toLowerCase() ?? '';
    if (!host.contains('youtube.com') && !host.contains('youtu.be')) {
      return 'Odkaz musí směřovat na youtube.com nebo youtu.be.';
    }
    return null;
  }

  /// Extrahuje 11znakové YouTube ID pro automatické předvyplnění náhledu.
  static String? extractYoutubeVideoId(String url) {
    final uri = Uri.tryParse(url.trim());
    if (uri == null) return null;
    final host = uri.host.toLowerCase();
    if (host.contains('youtu.be')) {
      final segment = uri.pathSegments.isNotEmpty ? uri.pathSegments.first : '';
      return segment.length == 11 ? segment : null;
    }
    if (host.contains('youtube.com')) {
      final v = uri.queryParameters['v'];
      if (v != null && v.length == 11) return v;
      if (uri.pathSegments.length >= 2 &&
          (uri.pathSegments[0] == 'shorts' || uri.pathSegments[0] == 'embed')) {
        final id = uri.pathSegments[1];
        return id.length == 11 ? id : null;
      }
    }
    return null;
  }

  /// Vrátí URL výchozího HQ náhledu z YouTube odkazu, pokud je platný.
  static String? suggestYoutubeThumbnail(String youtubeUrl) {
    final id = extractYoutubeVideoId(youtubeUrl);
    if (id == null) return null;
    return 'https://img.youtube.com/vi/$id/hqdefault.jpg';
  }

  static String? nonNegativeNumber(String? value, {String label = 'Hodnota'}) {
    if (value == null || value.trim().isEmpty) {
      return '$label je povinná.';
    }
    final parsed = parseFlexibleDouble(value);
    if (parsed == null || parsed < 0) {
      return '$label musí být nezáporné číslo.';
    }
    return null;
  }

  static String? percentRate(String? value, {String label = 'Sazba'}) {
    if (value == null || value.trim().isEmpty) {
      return '$label je povinná.';
    }
    final parsed = parseFlexibleDouble(value);
    if (parsed == null || parsed < 0 || parsed > 100) {
      return '$label musí být v rozsahu 0 až 100 %.';
    }
    return null;
  }

  static double? parseFlexibleDouble(String input) {
    final normalized = input.trim().replaceAll(' ', '').replaceAll(',', '.');
    return double.tryParse(normalized);
  }
}
