import 'dart:convert';

import 'package:http/http.dart' as http;

import '../core/utils/validators.dart';

class YoutubeVideoMetadata {
  const YoutubeVideoMetadata({
    required this.videoId,
    required this.thumbnailUrl,
    this.title,
    this.duration,
  });

  final String videoId;
  final String thumbnailUrl;
  final String? title;
  final String? duration;
}

/// Načítá název, délku a náhledový obrázek z YouTube URL bez potřeby API klíče.
class YoutubeMetadataService {
  YoutubeMetadataService({http.Client? client})
      : _client = client ?? http.Client();

  final http.Client _client;

  Future<YoutubeVideoMetadata?> fetchMetadata(String youtubeUrl) async {
    final videoId = AppValidators.extractYoutubeVideoId(youtubeUrl);
    if (videoId == null) return null;

    final canonicalUrl = 'https://www.youtube.com/watch?v=$videoId';
    String? title;
    String thumbnailUrl = 'https://img.youtube.com/vi/$videoId/hqdefault.jpg';
    String? duration;

    // 1. Spolehlivý název a náhled přes veřejný YouTube oEmbed endpoint.
    try {
      final oembedUri = Uri.https('www.youtube.com', '/oembed', {
        'url': canonicalUrl,
        'format': 'json',
      });
      final res = await _client
          .get(oembedUri)
          .timeout(const Duration(seconds: 6));
      if (res.statusCode == 200) {
        final decoded = jsonDecode(res.body);
        if (decoded is Map<String, dynamic>) {
          final rawTitle = decoded['title'] as String?;
          if (rawTitle != null && rawTitle.trim().isNotEmpty) {
            title = rawTitle.trim();
          }
          final rawThumb = decoded['thumbnail_url'] as String?;
          if (rawThumb != null && rawThumb.trim().isNotEmpty) {
            thumbnailUrl = rawThumb.trim();
          }
        }
      }
    } catch (_) {}

    // 2. Délka videa z HTML stránky YouTube (lengthSeconds nebo meta itemprop="duration").
    try {
      final pageRes = await _client.get(
        Uri.parse(canonicalUrl),
        headers: const {
          'Accept-Language': 'cs,en;q=0.8',
          'User-Agent':
              'Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0 Mobile Safari/537.36',
        },
      ).timeout(const Duration(seconds: 8));

      if (pageRes.statusCode == 200) {
        final seconds = extractDurationSecondsFromHtml(pageRes.body);
        if (seconds != null && seconds > 0) {
          duration = formatDuration(seconds);
        }
      }
    } catch (_) {}

    return YoutubeVideoMetadata(
      videoId: videoId,
      title: title,
      duration: duration,
      thumbnailUrl: thumbnailUrl,
    );
  }

  /// Extrahuje délku videa v sekundách z YouTube HTML (`lengthSeconds` nebo ISO8601 `PT...`).
  static int? extractDurationSecondsFromHtml(String html) {
    final lenMatch = RegExp(r'"lengthSeconds"\s*:\s*"(\d+)"').firstMatch(html);
    if (lenMatch != null) {
      final parsed = int.tryParse(lenMatch.group(1)!);
      if (parsed != null && parsed > 0) return parsed;
    }

    final isoMatch = RegExp(
      r'itemprop="duration"\s+content="(PT[^"]+)"',
      caseSensitive: false,
    ).firstMatch(html);
    if (isoMatch != null) {
      return parseIso8601DurationSeconds(isoMatch.group(1)!);
    }

    return null;
  }

  /// Převede ISO8601 délku (např. `PT3M24S`, `PT1H2M5S`) na sekundy.
  static int? parseIso8601DurationSeconds(String iso) {
    final match = RegExp(
      r'^PT(?:(\d+)H)?(?:(\d+)M)?(?:(\d+)S)?$',
      caseSensitive: false,
    ).firstMatch(iso.trim());
    if (match == null) return null;
    final hours = int.tryParse(match.group(1) ?? '0') ?? 0;
    final minutes = int.tryParse(match.group(2) ?? '0') ?? 0;
    final seconds = int.tryParse(match.group(3) ?? '0') ?? 0;
    final total = hours * 3600 + minutes * 60 + seconds;
    return total > 0 ? total : null;
  }

  /// Formátuje sekundy do čitelného tvaru pro UI (`3:24 min` nebo `1:02:05`).
  static String formatDuration(int totalSeconds) {
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    final seconds = totalSeconds % 60;
    final secStr = seconds.toString().padLeft(2, '0');
    if (hours > 0) {
      final minStr = minutes.toString().padLeft(2, '0');
      return '$hours:$minStr:$secStr';
    }
    return '$minutes:$secStr min';
  }
}
