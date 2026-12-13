import 'package:cloud_firestore/cloud_firestore.dart';

import 'firestore_helpers.dart';

/// Edukační obsah / právní vysvětlivka kompatibilní s klientským `LawExplanation`.
class LawExplanation {
  const LawExplanation({
    required this.id,
    required this.title,
    required this.statuteRef,
    required this.shortStatute,
    required this.category,
    required this.practicalMeaning,
    required this.employerTrick,
    required this.fullStatuteText,
    required this.videoTitle,
    required this.videoDuration,
    required this.videoThumbnailUrl,
    required this.youtubeUrl,
    required this.safeClauseSuggestion,
    required this.isPublished,
    required this.sortOrder,
    required this.version,
    required this.updatedAt,
  });

  static const List<String> defaultCategories = [
    'Povinné náležitosti',
    'Doplňková ujednání',
    'Dohody',
  ];

  final String id;
  final String title;
  final String statuteRef;
  final String shortStatute;
  final String category;
  final String practicalMeaning;
  final String employerTrick;
  final String fullStatuteText;
  final String videoTitle;
  final String videoDuration;
  final String videoThumbnailUrl;
  final String youtubeUrl;
  final String safeClauseSuggestion;
  final bool isPublished;
  final int sortOrder;
  final int version;
  final DateTime updatedAt;

  factory LawExplanation.fromMap(Map<String, dynamic> data, {required String docId}) {
    return LawExplanation(
      id: (data['id'] as String?)?.isNotEmpty == true
          ? data['id'] as String
          : docId,
      title: (data['title'] as String?) ?? '',
      statuteRef: (data['statuteRef'] as String?) ?? '',
      shortStatute: (data['shortStatute'] as String?) ?? '',
      category: (data['category'] as String?) ?? 'Povinné náležitosti',
      practicalMeaning: (data['practicalMeaning'] as String?) ?? '',
      employerTrick: (data['employerTrick'] as String?) ?? '',
      fullStatuteText: (data['fullStatuteText'] as String?) ?? '',
      videoTitle: (data['videoTitle'] as String?) ?? '',
      videoDuration: (data['videoDuration'] as String?) ?? '',
      videoThumbnailUrl: (data['videoThumbnailUrl'] as String?) ?? '',
      youtubeUrl: (data['youtubeUrl'] as String?) ?? '',
      safeClauseSuggestion: (data['safeClauseSuggestion'] as String?) ?? '',
      isPublished: (data['isPublished'] as bool?) ?? false,
      sortOrder: parseInt(data['sortOrder']),
      version: parseInt(data['version'], fallback: 1),
      updatedAt: parseFlexibleDateTime(data['updatedAt']) ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toMap({bool useTimestamp = true}) {
    return {
      'id': id,
      'title': title,
      'statuteRef': statuteRef,
      'shortStatute': shortStatute,
      'category': category,
      'practicalMeaning': practicalMeaning,
      'employerTrick': employerTrick,
      'fullStatuteText': fullStatuteText,
      'videoTitle': videoTitle,
      'videoDuration': videoDuration,
      'videoThumbnailUrl': videoThumbnailUrl,
      'youtubeUrl': youtubeUrl,
      'safeClauseSuggestion': safeClauseSuggestion,
      'isPublished': isPublished,
      'sortOrder': sortOrder,
      'version': version,
      'updatedAt':
          useTimestamp ? Timestamp.fromDate(updatedAt) : updatedAt.toIso8601String(),
    };
  }

  LawExplanation copyWith({
    String? id,
    String? title,
    String? statuteRef,
    String? shortStatute,
    String? category,
    String? practicalMeaning,
    String? employerTrick,
    String? fullStatuteText,
    String? videoTitle,
    String? videoDuration,
    String? videoThumbnailUrl,
    String? youtubeUrl,
    String? safeClauseSuggestion,
    bool? isPublished,
    int? sortOrder,
    int? version,
    DateTime? updatedAt,
  }) {
    return LawExplanation(
      id: id ?? this.id,
      title: title ?? this.title,
      statuteRef: statuteRef ?? this.statuteRef,
      shortStatute: shortStatute ?? this.shortStatute,
      category: category ?? this.category,
      practicalMeaning: practicalMeaning ?? this.practicalMeaning,
      employerTrick: employerTrick ?? this.employerTrick,
      fullStatuteText: fullStatuteText ?? this.fullStatuteText,
      videoTitle: videoTitle ?? this.videoTitle,
      videoDuration: videoDuration ?? this.videoDuration,
      videoThumbnailUrl: videoThumbnailUrl ?? this.videoThumbnailUrl,
      youtubeUrl: youtubeUrl ?? this.youtubeUrl,
      safeClauseSuggestion: safeClauseSuggestion ?? this.safeClauseSuggestion,
      isPublished: isPublished ?? this.isPublished,
      sortOrder: sortOrder ?? this.sortOrder,
      version: version ?? this.version,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
