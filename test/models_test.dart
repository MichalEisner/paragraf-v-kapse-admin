import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:paragraf_v_kapse_admin/core/utils/validators.dart';
import 'package:paragraf_v_kapse_admin/models/admin_user.dart';
import 'package:paragraf_v_kapse_admin/models/feedback_ticket.dart';
import 'package:paragraf_v_kapse_admin/models/law_explanation.dart';
import 'package:paragraf_v_kapse_admin/models/notification_campaign.dart';
import 'package:paragraf_v_kapse_admin/models/sync_manifest.dart';
import 'package:paragraf_v_kapse_admin/models/tax_parameters.dart';

void main() {
  group('FeedbackTicket model', () {
    test('parses ISO8601 string createdAt, null userEmail and inline messages', () {
      final ticket = FeedbackTicket.fromMap(
        {
          'id': 't_100',
          'title': 'Nesrovnalost u výpočtu dovolené',
          'category': 'Právní nesrovnalost',
          'description': 'Jak se počítá dovolená u DPP?',
          'createdAt': '2026-10-01T10:15:00.000Z',
          'updatedAt': Timestamp.fromDate(DateTime.utc(2026, 10, 2, 12, 0)),
          'status': 'inProgress',
          'userEmail': null,
          'includeDiagnostics': true,
          'diagnosticsData': {'os': 'Android 15'},
          'messages': [
            {
              'id': 'm1',
              'sender': 'user',
              'senderName': 'Anonym',
              'text': 'Prosím o radu.',
              'timestamp': '2026-10-01T10:15:00.000Z',
            }
          ],
        },
        docId: 't_100',
      );

      expect(ticket.id, 't_100');
      expect(ticket.status, TicketStatus.inProgress);
      expect(ticket.hasEmail, isFalse);
      expect(ticket.userEmail, isNull);
      expect(ticket.createdAt.toUtc().year, 2026);
      expect(ticket.messages, hasLength(1));
      expect(ticket.messages.first.sender, TicketMessageSender.user);
    });
  });

  group('LawExplanation model', () {
    test('round-trips all client and admin fields', () {
      final now = DateTime.utc(2026, 11, 1, 8, 30);
      final source = LawExplanation(
        id: 'misto_vykonu',
        title: 'Místo výkonu práce',
        statuteRef: '§ 34 odst. 1 písm. b) ZP',
        shortStatute: '§ 34 ZP',
        category: 'Analýza rizika',
        practicalMeaning: 'Význam v praxi',
        employerTrick: 'Trik zaměstnavatele',
        fullStatuteText: 'Plné znění zákona',
        videoTitle: 'Video výklad',
        videoDuration: '3:24 min',
        videoThumbnailUrl: 'https://img.youtube.com/vi/dQw4w9WgXcQ/hqdefault.jpg',
        youtubeUrl: 'https://www.youtube.com/watch?v=dQw4w9WgXcQ',
        safeClauseSuggestion: 'Bezpečná doložka',
        isPublished: true,
        sortOrder: 2,
        version: 5,
        updatedAt: now,
      );

      final map = source.toMap(useTimestamp: true);
      final decoded = LawExplanation.fromMap(map, docId: 'misto_vykonu');

      expect(decoded.id, 'misto_vykonu');
      expect(decoded.title, source.title);
      expect(decoded.isPublished, isTrue);
      expect(decoded.sortOrder, 2);
      expect(decoded.version, 5);
      expect(decoded.safeClauseSuggestion, 'Bezpečná doložka');
    });
  });

  group('TaxParameters & Validators', () {
    test('detects typo when tax rate is entered as 15 instead of 0.15', () {
      final typo = TaxParameters.defaults().copyWith(taxRate: 15.0);
      expect(typo.sanityWarnings, isNotEmpty);

      final valid = TaxParameters.defaults();
      expect(valid.sanityWarnings, isEmpty);
    });

    test('extracts YouTube ID and suggests thumbnail', () {
      const url = 'https://youtu.be/dQw4w9WgXcQ';
      expect(AppValidators.optionalYoutubeUrl(url), isNull);
      expect(
        AppValidators.suggestYoutubeThumbnail(url),
        'https://img.youtube.com/vi/dQw4w9WgXcQ/hqdefault.jpg',
      );
    });
  });

  group('SyncManifest & NotificationCampaign', () {
    test('parses SyncManifest and NotificationCampaign', () {
      final manifest = SyncManifest.fromMap({
        'lawExplanationsVersion': 7,
        'taxParametersVersion': 3,
        'lastUpdatedAt': '2026-12-10T10:00:00.000Z',
      });
      expect(manifest.lawExplanationsVersion, 7);
      expect(manifest.taxParametersVersion, 3);

      final campaign = NotificationCampaign.fromMap(
        {
          'title': 'Novinka',
          'body': 'Text',
          'topic': 'law_updates',
          'actionType': 'open_explanations',
          'sentAt': '2026-12-10T11:00:00.000Z',
          'sentByUid': 'u1',
          'status': 'sent',
        },
        docId: 'c1',
      );
      expect(campaign.topic, NotificationTopic.lawUpdates);
      expect(campaign.actionType, NotificationActionType.openExplanations);
      expect(campaign.status, NotificationCampaignStatus.sent);
    });
  });

  group('AdminUser nickname priority', () {
    test('prefers nickname over displayName and email', () {
      const withNick = AdminUser(
        uid: 'u1',
        email: 'michal@example.cz',
        displayName: 'Michal Google',
        nickname: 'Michal – Podpora',
        verifiedByClaim: true,
        verifiedByCollection: true,
      );
      expect(withNick.effectiveName, 'Michal – Podpora');

      const withoutNick = AdminUser(
        uid: 'u2',
        email: 'michal@example.cz',
        displayName: 'Michal Google',
        verifiedByClaim: true,
        verifiedByCollection: true,
      );
      expect(withoutNick.effectiveName, 'Michal Google');
    });
  });
}
