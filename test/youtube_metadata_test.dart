import 'package:flutter_test/flutter_test.dart';
import 'package:paragraf_v_kapse_admin/services/youtube_metadata_service.dart';

void main() {
  group('YoutubeMetadataService parsing & formatting', () {
    test('formats seconds into Czech video duration string', () {
      expect(YoutubeMetadataService.formatDuration(204), '3:24 min');
      expect(YoutubeMetadataService.formatDuration(65), '1:05 min');
      expect(YoutubeMetadataService.formatDuration(3725), '1:02:05');
    });

    test('parses ISO8601 duration strings', () {
      expect(
        YoutubeMetadataService.parseIso8601DurationSeconds('PT3M24S'),
        204,
      );
      expect(
        YoutubeMetadataService.parseIso8601DurationSeconds('PT1H2M5S'),
        3725,
      );
      expect(
        YoutubeMetadataService.parseIso8601DurationSeconds('PT45S'),
        45,
      );
    });

    test('extracts duration from YouTube HTML lengthSeconds or meta tag', () {
      expect(
        YoutubeMetadataService.extractDurationSecondsFromHtml(
          '{"videoDetails":{"lengthSeconds":"204","title":"Test"}}',
        ),
        204,
      );
      expect(
        YoutubeMetadataService.extractDurationSecondsFromHtml(
          '<meta itemprop="duration" content="PT4M15S">',
        ),
        255,
      );
    });
  });
}
