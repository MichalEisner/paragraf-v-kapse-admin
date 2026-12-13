import 'package:cloud_firestore/cloud_firestore.dart';

import 'firestore_helpers.dart';

/// Cílové FCM téma hromadné notifikace.
enum NotificationTopic {
  allUsers('all_users', 'Všichni uživatelé', 'Odešle se všem zařízením s aktivními notifikacemi'),
  lawUpdates('law_updates', 'Právní aktualizace', 'Nové a upravené paragrafy či výklad práva'),
  calculatorUpdates('calculator_updates', 'Změny kalkulačky', 'Aktualizace daňových sazeb a limitů dohod');

  const NotificationTopic(this.wireValue, this.labelCs, this.descriptionCs);

  final String wireValue;
  final String labelCs;
  final String descriptionCs;

  static NotificationTopic fromString(String? value) {
    switch (value) {
      case 'law_updates':
        return NotificationTopic.lawUpdates;
      case 'calculator_updates':
        return NotificationTopic.calculatorUpdates;
      case 'all_users':
      default:
        return NotificationTopic.allUsers;
    }
  }
}

/// Cílová akce po klepnutí na push notifikaci v klientské aplikaci.
enum NotificationActionType {
  none('none', 'Pouze otevřít aplikaci'),
  openExplanations('open_explanations', 'Otevřít vysvětlivky paragrafů'),
  openCalculator('open_calculator', 'Otevřít mzdovou kalkulačku');

  const NotificationActionType(this.wireValue, this.labelCs);

  final String wireValue;
  final String labelCs;

  static NotificationActionType fromString(String? value) {
    switch (value) {
      case 'open_explanations':
        return NotificationActionType.openExplanations;
      case 'open_calculator':
        return NotificationActionType.openCalculator;
      case 'none':
      default:
        return NotificationActionType.none;
    }
  }
}

enum NotificationCampaignStatus {
  sending('sending', 'Odesílá se'),
  sent('sent', 'Odesláno'),
  failed('failed', 'Chyba');

  const NotificationCampaignStatus(this.wireValue, this.labelCs);

  final String wireValue;
  final String labelCs;

  static NotificationCampaignStatus fromString(String? value) {
    switch (value) {
      case 'sent':
        return NotificationCampaignStatus.sent;
      case 'failed':
        return NotificationCampaignStatus.failed;
      case 'sending':
      default:
        return NotificationCampaignStatus.sending;
    }
  }
}

/// Záznam kampaně hromadné push notifikace (`notification_campaigns`).
class NotificationCampaign {
  const NotificationCampaign({
    required this.id,
    required this.title,
    required this.body,
    required this.topic,
    required this.actionType,
    required this.sentAt,
    required this.sentByUid,
    required this.status,
    this.errorMessage,
  });

  final String id;
  final String title;
  final String body;
  final NotificationTopic topic;
  final NotificationActionType actionType;
  final DateTime sentAt;
  final String sentByUid;
  final NotificationCampaignStatus status;
  final String? errorMessage;

  factory NotificationCampaign.fromMap(
    Map<String, dynamic> data, {
    required String docId,
  }) {
    return NotificationCampaign(
      id: (data['id'] as String?)?.isNotEmpty == true
          ? data['id'] as String
          : docId,
      title: (data['title'] as String?) ?? '',
      body: (data['body'] as String?) ?? '',
      topic: NotificationTopic.fromString(data['topic'] as String?),
      actionType: NotificationActionType.fromString(data['actionType'] as String?),
      sentAt: parseFlexibleDateTime(data['sentAt']) ?? DateTime.now(),
      sentByUid: (data['sentByUid'] as String?) ?? '',
      status: NotificationCampaignStatus.fromString(data['status'] as String?),
      errorMessage: data['errorMessage'] as String?,
    );
  }

  Map<String, dynamic> toMap({bool useTimestamp = true}) {
    return {
      'id': id,
      'title': title,
      'body': body,
      'topic': topic.wireValue,
      'actionType': actionType.wireValue,
      'sentAt': useTimestamp ? Timestamp.fromDate(sentAt) : sentAt.toIso8601String(),
      'sentByUid': sentByUid,
      'status': status.wireValue,
      if (errorMessage != null) 'errorMessage': errorMessage,
    };
  }
}
