import 'package:cloud_firestore/cloud_firestore.dart';

import 'firestore_helpers.dart';

/// Stav hlášení / zpětné vazby uživatele.
enum TicketStatus {
  submitted('submitted', 'Předáno'),
  inProgress('inProgress', 'V řešení'),
  resolved('resolved', 'Vyřešeno'),
  closed('closed', 'Uzavřeno');

  const TicketStatus(this.wireValue, this.labelCs);

  final String wireValue;
  final String labelCs;

  bool get isOpen => this == submitted || this == inProgress;

  static TicketStatus fromString(String? value) {
    switch (value) {
      case 'inProgress':
      case 'in_progress':
        return TicketStatus.inProgress;
      case 'resolved':
        return TicketStatus.resolved;
      case 'closed':
        return TicketStatus.closed;
      case 'submitted':
      default:
        return TicketStatus.submitted;
    }
  }
}

/// Odesílatel zprávy v chatovacím vlákně tiketu.
enum TicketMessageSender {
  user('user', 'Uživatel'),
  admin('admin', 'Administrátor'),
  system('system', 'Systém');

  const TicketMessageSender(this.wireValue, this.labelCs);

  final String wireValue;
  final String labelCs;

  static TicketMessageSender fromString(String? value) {
    switch (value) {
      case 'admin':
        return TicketMessageSender.admin;
      case 'system':
        return TicketMessageSender.system;
      case 'user':
      default:
        return TicketMessageSender.user;
    }
  }
}

/// Jednotlivá zpráva v historii hlášení (`TicketMessage`).
class TicketMessage {
  const TicketMessage({
    required this.id,
    required this.sender,
    required this.senderName,
    required this.text,
    required this.timestamp,
  });

  final String id;
  final TicketMessageSender sender;
  final String senderName;
  final String text;
  final DateTime timestamp;

  factory TicketMessage.fromMap(Map<String, dynamic> data, {String? fallbackId}) {
    return TicketMessage(
      id: (data['id'] as String?) ?? fallbackId ?? '',
      sender: TicketMessageSender.fromString(data['sender'] as String?),
      senderName: (data['senderName'] as String?) ?? '',
      text: (data['text'] as String?) ?? '',
      timestamp: parseFlexibleDateTime(data['timestamp']) ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toMap({bool useTimestamp = true}) {
    return {
      'id': id,
      'sender': sender.wireValue,
      'senderName': senderName,
      'text': text,
      'timestamp': useTimestamp
          ? Timestamp.fromDate(timestamp)
          : timestamp.toIso8601String(),
    };
  }
}

/// Model hlášení a zpětné vazby kompatibilní s klientským `FeedbackTicket`.
class FeedbackTicket {
  const FeedbackTicket({
    required this.id,
    required this.title,
    required this.category,
    required this.description,
    required this.createdAt,
    required this.updatedAt,
    required this.status,
    this.userEmail,
    this.includeDiagnostics = false,
    this.diagnosticsData,
    this.adminNote,
    this.fcmToken,
    this.messages = const [],
  });

  static const List<String> defaultCategories = [
    'Chyba v aplikaci',
    'Návrh na zlepšení',
    'Právní nesrovnalost',
    'Jiné',
  ];

  final String id;
  final String title;
  final String category;
  final String description;
  final DateTime createdAt;
  final DateTime updatedAt;
  final TicketStatus status;

  /// Volitelný e-mail; v klientské aplikaci není vyžadováno přihlášení, proto bývá null.
  final String? userEmail;
  final bool includeDiagnostics;
  final Map<String, dynamic>? diagnosticsData;
  final String? adminNote;
  final String? fcmToken;
  final List<TicketMessage> messages;

  bool get hasEmail => userEmail != null && userEmail!.trim().isNotEmpty;
  bool get hasFcmToken => fcmToken != null && fcmToken!.trim().isNotEmpty;

  factory FeedbackTicket.fromMap(Map<String, dynamic> data, {required String docId}) {
    final created = parseFlexibleDateTime(data['createdAt']) ?? DateTime.now();
    final updated = parseFlexibleDateTime(data['updatedAt']) ?? created;
    final rawDiag = data['diagnosticsData'];
    final rawMessages = data['messages'];

    final parsedMessages = <TicketMessage>[];
    if (rawMessages is List) {
      for (var i = 0; i < rawMessages.length; i++) {
        final item = rawMessages[i];
        if (item is Map<String, dynamic>) {
          parsedMessages.add(TicketMessage.fromMap(item, fallbackId: 'inline_$i'));
        } else if (item is Map) {
          parsedMessages.add(
            TicketMessage.fromMap(
              Map<String, dynamic>.from(item),
              fallbackId: 'inline_$i',
            ),
          );
        }
      }
    }

    final rawCategory = (data['category'] as String?)?.trim() ?? 'Jiné';
    final normalizedCategory = rawCategory == 'Právní dotaz / nesrovnalost'
        ? 'Právní nesrovnalost'
        : rawCategory;

    return FeedbackTicket(
      id: (data['id'] as String?)?.isNotEmpty == true
          ? data['id'] as String
          : docId,
      title: (data['title'] as String?) ?? '(Bez předmětu)',
      category: normalizedCategory,
      description: (data['description'] as String?) ?? '',
      createdAt: created,
      updatedAt: updated,
      status: TicketStatus.fromString(data['status'] as String?),
      userEmail: (data['userEmail'] as String?)?.trim().isEmpty == true
          ? null
          : (data['userEmail'] as String?)?.trim(),
      includeDiagnostics: (data['includeDiagnostics'] as bool?) ?? false,
      diagnosticsData: rawDiag is Map
          ? Map<String, dynamic>.from(rawDiag)
          : null,
      adminNote: data['adminNote'] as String?,
      fcmToken: data['fcmToken'] as String?,
      messages: parsedMessages,
    );
  }

  Map<String, dynamic> toMap({bool useTimestamp = true}) {
    return {
      'id': id,
      'title': title,
      'category': category,
      'description': description,
      'createdAt':
          useTimestamp ? Timestamp.fromDate(createdAt) : createdAt.toIso8601String(),
      'updatedAt':
          useTimestamp ? Timestamp.fromDate(updatedAt) : updatedAt.toIso8601String(),
      'status': status.wireValue,
      'userEmail': userEmail,
      'includeDiagnostics': includeDiagnostics,
      'diagnosticsData': diagnosticsData,
      'adminNote': adminNote,
      'fcmToken': fcmToken,
      if (messages.isNotEmpty)
        'messages': messages.map((m) => m.toMap(useTimestamp: useTimestamp)).toList(),
    };
  }

  FeedbackTicket copyWith({
    String? id,
    String? title,
    String? category,
    String? description,
    DateTime? createdAt,
    DateTime? updatedAt,
    TicketStatus? status,
    String? userEmail,
    bool? includeDiagnostics,
    Map<String, dynamic>? diagnosticsData,
    String? adminNote,
    String? fcmToken,
    List<TicketMessage>? messages,
  }) {
    return FeedbackTicket(
      id: id ?? this.id,
      title: title ?? this.title,
      category: category ?? this.category,
      description: description ?? this.description,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      status: status ?? this.status,
      userEmail: userEmail ?? this.userEmail,
      includeDiagnostics: includeDiagnostics ?? this.includeDiagnostics,
      diagnosticsData: diagnosticsData ?? this.diagnosticsData,
      adminNote: adminNote ?? this.adminNote,
      fcmToken: fcmToken ?? this.fcmToken,
      messages: messages ?? this.messages,
    );
  }
}
