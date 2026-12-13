import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:uuid/uuid.dart';

import '../models/notification_campaign.dart';
import 'demo_seed_data.dart';

/// Repozitář pro rozesílání hromadných notifikací přes Cloud Functions a historii kampaní.
abstract class NotificationRepository {
  Stream<List<NotificationCampaign>> watchCampaigns();
  Future<NotificationCampaign> sendCampaign({
    required String title,
    required String body,
    required NotificationTopic topic,
    required NotificationActionType actionType,
    required String sentByUid,
  });
}

class FirestoreNotificationRepository implements NotificationRepository {
  FirestoreNotificationRepository({
    FirebaseFirestore? firestore,
    FirebaseFunctions? functions,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _functions = functions ??
            FirebaseFunctions.instanceFor(region: 'europe-west1');

  final FirebaseFirestore _firestore;
  final FirebaseFunctions _functions;

  CollectionReference<Map<String, dynamic>> get _col =>
      _firestore.collection('notification_campaigns');

  @override
  Stream<List<NotificationCampaign>> watchCampaigns() {
    return _col
        .orderBy('sentAt', descending: true)
        .limit(50)
        .snapshots()
        .map((snap) => snap.docs
            .map((d) => NotificationCampaign.fromMap(d.data(), docId: d.id))
            .toList());
  }

  @override
  Future<NotificationCampaign> sendCampaign({
    required String title,
    required String body,
    required NotificationTopic topic,
    required NotificationActionType actionType,
    required String sentByUid,
  }) async {
    final callable = _functions.httpsCallable('sendCampaignNotification');
    final response = await callable.call<Map<String, dynamic>>({
      'title': title.trim(),
      'body': body.trim(),
      'topic': topic.wireValue,
      'actionType': actionType.wireValue,
    });

    final data = response.data;
    final campaignId = (data['campaignId'] as String?) ?? '';
    return NotificationCampaign(
      id: campaignId,
      title: title.trim(),
      body: body.trim(),
      topic: topic,
      actionType: actionType,
      sentAt: DateTime.now(),
      sentByUid: sentByUid,
      status: NotificationCampaignStatus.fromString(data['status'] as String?),
      errorMessage: data['errorMessage'] as String?,
    );
  }
}

class DemoNotificationRepository implements NotificationRepository {
  DemoNotificationRepository({List<NotificationCampaign>? initial})
      : _campaigns = List<NotificationCampaign>.from(
          initial ?? DemoSeedData.campaigns,
        );

  final List<NotificationCampaign> _campaigns;
  final _controller = StreamController<List<NotificationCampaign>>.broadcast();
  static const _uuid = Uuid();

  @override
  Stream<List<NotificationCampaign>> watchCampaigns() async* {
    yield List<NotificationCampaign>.unmodifiable(_campaigns);
    yield* _controller.stream;
  }

  @override
  Future<NotificationCampaign> sendCampaign({
    required String title,
    required String body,
    required NotificationTopic topic,
    required NotificationActionType actionType,
    required String sentByUid,
  }) async {
    final campaign = NotificationCampaign(
      id: 'cmp_${_uuid.v4().substring(0, 8)}',
      title: title.trim(),
      body: body.trim(),
      topic: topic,
      actionType: actionType,
      sentAt: DateTime.now(),
      sentByUid: sentByUid,
      status: NotificationCampaignStatus.sent,
    );
    _campaigns.insert(0, campaign);
    _controller.add(List<NotificationCampaign>.unmodifiable(_campaigns));
    return campaign;
  }
}
