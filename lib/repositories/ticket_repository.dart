import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:uuid/uuid.dart';

import '../models/feedback_ticket.dart';
import 'demo_seed_data.dart';

/// Výsledek odeslání odpovědi administrátora na tiket.
class TicketReplyResult {
  const TicketReplyResult({
    this.pushSent = false,
    this.pushErrorMessage,
  });

  final bool pushSent;
  final String? pushErrorMessage;
}

/// Repozitář pro správu uživatelských hlášení (`feedback_tickets`).
abstract class TicketRepository {
  Stream<List<FeedbackTicket>> watchTickets();
  Stream<FeedbackTicket?> watchTicket(String ticketId);
  Stream<List<TicketMessage>> watchMessages(String ticketId);

  Future<void> updateStatus({
    required String ticketId,
    required TicketStatus newStatus,
    required String adminName,
  });

  Future<void> updateAdminNote({
    required String ticketId,
    required String adminNote,
  });

  Future<TicketReplyResult> sendAdminReply({
    required String ticketId,
    required String text,
    required String adminName,
    bool sendPush = false,
  });
}

class FirestoreTicketRepository implements TicketRepository {
  FirestoreTicketRepository({
    FirebaseFirestore? firestore,
    FirebaseFunctions? functions,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _functions = functions ??
            FirebaseFunctions.instanceFor(region: 'europe-west1');

  final FirebaseFirestore _firestore;
  final FirebaseFunctions _functions;
  static const _uuid = Uuid();

  CollectionReference<Map<String, dynamic>> get _ticketsRef =>
      _firestore.collection('feedback_tickets');

  @override
  Stream<List<FeedbackTicket>> watchTickets() {
    return _ticketsRef
        .orderBy('updatedAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs
            .map((doc) => FeedbackTicket.fromMap(doc.data(), docId: doc.id))
            .toList());
  }

  @override
  Stream<FeedbackTicket?> watchTicket(String ticketId) {
    return _ticketsRef.doc(ticketId).snapshots().map((snap) {
      final data = snap.data();
      if (!snap.exists || data == null) return null;
      return FeedbackTicket.fromMap(data, docId: snap.id);
    });
  }

  @override
  Stream<List<TicketMessage>> watchMessages(String ticketId) {
    return _ticketsRef
        .doc(ticketId)
        .collection('messages')
        .orderBy('timestamp', descending: false)
        .snapshots()
        .asyncMap((subSnap) async {
      final subMessages = subSnap.docs
          .map((d) => TicketMessage.fromMap(d.data(), fallbackId: d.id))
          .toList();

      // Hybridní podpora: pokud by klient zapsal zprávy přímo do pole `messages`,
      // sloučíme je se subkolekcí a seřadíme chronologicky.
      final parentSnap = await _ticketsRef.doc(ticketId).get();
      final parentData = parentSnap.data();
      if (parentData == null) return subMessages;

      final inline =
          FeedbackTicket.fromMap(parentData, docId: ticketId).messages;
      if (inline.isEmpty) return subMessages;

      final merged = <String, TicketMessage>{
        for (final msg in inline) msg.id: msg,
        for (final msg in subMessages) msg.id: msg,
      }.values.toList()
        ..sort((a, b) => a.timestamp.compareTo(b.timestamp));

      return merged;
    });
  }

  @override
  Future<void> updateStatus({
    required String ticketId,
    required TicketStatus newStatus,
    required String adminName,
  }) async {
    final now = DateTime.now();
    final msgId = _uuid.v4();
    final systemMsg = TicketMessage(
      id: msgId,
      sender: TicketMessageSender.system,
      senderName: adminName,
      text: 'Stav hlášení změněn na „${newStatus.labelCs}“.',
      timestamp: now,
    );

    final batch = _firestore.batch();
    final docRef = _ticketsRef.doc(ticketId);
    batch.update(docRef, {
      'status': newStatus.wireValue,
      'updatedAt': Timestamp.fromDate(now),
    });
    batch.set(
      docRef.collection('messages').doc(msgId),
      systemMsg.toMap(useTimestamp: true),
    );
    await batch.commit();
  }

  @override
  Future<void> updateAdminNote({
    required String ticketId,
    required String adminNote,
  }) async {
    await _ticketsRef.doc(ticketId).update({
      'adminNote': adminNote.trim().isEmpty ? null : adminNote.trim(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  @override
  Future<TicketReplyResult> sendAdminReply({
    required String ticketId,
    required String text,
    required String adminName,
    bool sendPush = false,
  }) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return const TicketReplyResult();

    final now = DateTime.now();
    final msgId = _uuid.v4();
    final message = TicketMessage(
      id: msgId,
      sender: TicketMessageSender.admin,
      senderName: adminName,
      text: trimmed,
      timestamp: now,
    );

    final batch = _firestore.batch();
    final docRef = _ticketsRef.doc(ticketId);
    batch.set(
      docRef.collection('messages').doc(msgId),
      message.toMap(useTimestamp: true),
    );
    batch.update(docRef, {
      'updatedAt': Timestamp.fromDate(now),
    });
    await batch.commit();

    if (!sendPush) {
      return const TicketReplyResult(pushSent: false);
    }

    try {
      await _functions.httpsCallable('notifyTicketReply').call<dynamic>({
        'ticketId': ticketId,
        'replyText': trimmed,
      });
      return const TicketReplyResult(pushSent: true);
    } on FirebaseFunctionsException catch (e) {
      final msg = e.code == 'not-found'
          ? 'Cloud Function notifyTicketReply zatím není nasazena ve Firebase.'
          : (e.message ?? e.code);
      return TicketReplyResult(pushSent: false, pushErrorMessage: msg);
    } catch (_) {
      return const TicketReplyResult(
        pushSent: false,
        pushErrorMessage: 'Push notifikaci se nepodařilo odeslat.',
      );
    }
  }
}

/// In-memory ukázkový a testovací repozitář tiketů.
class DemoTicketRepository implements TicketRepository {
  DemoTicketRepository({List<FeedbackTicket>? initial})
      : _tickets = List<FeedbackTicket>.from(initial ?? DemoSeedData.tickets);

  final List<FeedbackTicket> _tickets;
  final _controller = StreamController<List<FeedbackTicket>>.broadcast();
  static const _uuid = Uuid();

  void _emit() {
    final sorted = List<FeedbackTicket>.from(_tickets)
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    _controller.add(sorted);
  }

  @override
  Stream<List<FeedbackTicket>> watchTickets() async* {
    final sorted = List<FeedbackTicket>.from(_tickets)
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    yield sorted;
    yield* _controller.stream;
  }

  @override
  Stream<FeedbackTicket?> watchTicket(String ticketId) {
    return watchTickets().map((list) {
      for (final item in list) {
        if (item.id == ticketId) return item;
      }
      return null;
    });
  }

  @override
  Stream<List<TicketMessage>> watchMessages(String ticketId) {
    return watchTicket(ticketId).map((ticket) {
      if (ticket == null) return const [];
      final msgs = List<TicketMessage>.from(ticket.messages)
        ..sort((a, b) => a.timestamp.compareTo(b.timestamp));
      return msgs;
    });
  }

  @override
  Future<void> updateStatus({
    required String ticketId,
    required TicketStatus newStatus,
    required String adminName,
  }) async {
    final idx = _tickets.indexWhere((t) => t.id == ticketId);
    if (idx == -1) return;
    final now = DateTime.now();
    final current = _tickets[idx];
    final systemMsg = TicketMessage(
      id: _uuid.v4(),
      sender: TicketMessageSender.system,
      senderName: adminName,
      text: 'Stav hlášení změněn na „${newStatus.labelCs}“.',
      timestamp: now,
    );
    _tickets[idx] = current.copyWith(
      status: newStatus,
      updatedAt: now,
      messages: [...current.messages, systemMsg],
    );
    _emit();
  }

  @override
  Future<void> updateAdminNote({
    required String ticketId,
    required String adminNote,
  }) async {
    final idx = _tickets.indexWhere((t) => t.id == ticketId);
    if (idx == -1) return;
    final current = _tickets[idx];
    _tickets[idx] = current.copyWith(
      adminNote: adminNote.trim().isEmpty ? null : adminNote.trim(),
      updatedAt: DateTime.now(),
    );
    _emit();
  }

  @override
  Future<TicketReplyResult> sendAdminReply({
    required String ticketId,
    required String text,
    required String adminName,
    bool sendPush = false,
  }) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return const TicketReplyResult();
    final idx = _tickets.indexWhere((t) => t.id == ticketId);
    if (idx == -1) return const TicketReplyResult();
    final now = DateTime.now();
    final current = _tickets[idx];
    final reply = TicketMessage(
      id: _uuid.v4(),
      sender: TicketMessageSender.admin,
      senderName: adminName,
      text: trimmed,
      timestamp: now,
    );
    _tickets[idx] = current.copyWith(
      updatedAt: now,
      messages: [...current.messages, reply],
    );
    _emit();
    return TicketReplyResult(pushSent: sendPush);
  }
}
