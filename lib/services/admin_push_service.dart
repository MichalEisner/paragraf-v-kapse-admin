import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Služba pro registraci FCM tokenu administrátora do `admins/{uid}`
/// a zpracování příchozích push notifikací o nových tiketech a zprávách.
class AdminPushService {
  AdminPushService({
    FirebaseMessaging? messaging,
    FirebaseFirestore? firestore,
    FirebaseFunctions? functions,
    FlutterSecureStorage? storage,
  })  : _messaging = messaging ?? FirebaseMessaging.instance,
        _firestore = firestore ?? FirebaseFirestore.instance,
        _functions = functions ??
            FirebaseFunctions.instanceFor(region: 'europe-west1'),
        _storage = storage ?? const FlutterSecureStorage();

  static const _pushPrefKey = 'admin_push_notifications_enabled';

  final FirebaseMessaging _messaging;
  final FirebaseFirestore _firestore;
  final FirebaseFunctions _functions;
  final FlutterSecureStorage _storage;

  Future<bool> isPushEnabled() async {
    try {
      final raw = await _storage.read(key: _pushPrefKey);
      return raw != 'false';
    } catch (_) {
      return true;
    }
  }

  Future<void> setPushEnabled(bool enabled) async {
    try {
      await _storage.write(key: _pushPrefKey, value: enabled.toString());
    } catch (_) {}
  }

  StreamSubscription<String>? _tokenRefreshSub;
  StreamSubscription<RemoteMessage>? _onMessageSub;
  StreamSubscription<RemoteMessage>? _onOpenedAppSub;

  String _lastStatus = 'Neaktivní';
  String get lastStatus => _lastStatus;

  /// Vyžádá oprávnění, uloží FCM token do `admins/{uid}` a napojí handlery.
  Future<String> initializeForAdmin({
    required String adminUid,
    required void Function(String ticketId) onOpenTicket,
    required void Function(String title, String body, String? ticketId)
        onForegroundMessage,
  }) async {
    await disposeListeners();

    try {
      final settings = await _messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );

      if (settings.authorizationStatus == AuthorizationStatus.denied) {
        _lastStatus = 'Oprávnění k oznámením zamítnuto v systému';
        return _lastStatus;
      }

      if (!kIsWeb) {
        await _messaging.setForegroundNotificationPresentationOptions(
          alert: true,
          badge: true,
          sound: true,
        );
      }

      final token = await _messaging.getToken();
      if (token != null && token.trim().isNotEmpty) {
        await _saveToken(adminUid, token.trim());
        _lastStatus = 'Aktivní (token uložen)';
      } else {
        _lastStatus = 'FCM token nebyl získán (zkontrolujte Google Play Services)';
      }

      _tokenRefreshSub = _messaging.onTokenRefresh.listen((newToken) {
        if (newToken.trim().isNotEmpty) {
          _saveToken(adminUid, newToken.trim());
        }
      });

      _onMessageSub = FirebaseMessaging.onMessage.listen((message) {
        final title = message.notification?.title ?? 'Nové hlášení';
        final body = message.notification?.body ?? '';
        final ticketId = _extractTicketId(message.data);
        onForegroundMessage(title, body, ticketId);
      });

      _onOpenedAppSub = FirebaseMessaging.onMessageOpenedApp.listen((message) {
        final ticketId = _extractTicketId(message.data);
        if (ticketId != null) {
          onOpenTicket(ticketId);
        }
      });

      // Zpracování případu, kdy byla aplikace spuštěna klepnutím na notifikaci.
      final initialMessage = await _messaging.getInitialMessage();
      if (initialMessage != null) {
        final ticketId = _extractTicketId(initialMessage.data);
        if (ticketId != null) {
          onOpenTicket(ticketId);
        }
      }
      return _lastStatus;
    } catch (e) {
      _lastStatus = 'Chyba registrace: $e';
      debugPrint('AdminPushService error: $e');
      return _lastStatus;
    }
  }

  /// Zavolá diagnostickou Cloud Function a vrátí čitelný výsledek doručení.
  Future<String> sendSelfTestNotification() async {
    try {
      final res = await _functions
          .httpsCallable('sendTestAdminNotification')
          .call<dynamic>();
      final data = Map<String, dynamic>.from(res.data as Map);
      final tokens = (data['tokenCount'] as num?)?.toInt() ?? 0;
      final ok = (data['successCount'] as num?)?.toInt() ?? 0;
      final fail = (data['failureCount'] as num?)?.toInt() ?? 0;
      final rawErrors = data['errors'];
      final errors = rawErrors is List
          ? rawErrors.map((e) => '$e').toList()
          : const <String>[];
      if (errors.isNotEmpty) {
        return 'Tokeny: $tokens, úspěch: $ok, chyby: $fail (${errors.first})';
      }
      return 'Odesláno na $ok z $tokens zařízení (chyb: $fail).';
    } on FirebaseFunctionsException catch (e) {
      if (e.code == 'not-found') {
        return 'Funkce sendTestAdminNotification zatím není nasazena (spusťte firebase deploy --only functions).';
      }
      return 'Chyba funkce (${e.code}): ${e.message ?? ''}';
    } catch (e) {
      return 'Chyba testu oznámení: $e';
    }
  }

  /// Odebere FCM token aktuálního zařízení z `admins/{uid}` při odhlášení.
  Future<void> unregisterForAdmin(String adminUid) async {
    await disposeListeners();
    try {
      final token = await _messaging.getToken();
      if (token != null && token.trim().isNotEmpty) {
        await _firestore.collection('admins').doc(adminUid).set(
          {
            'fcmTokens': FieldValue.arrayRemove([token.trim()]),
          },
          SetOptions(merge: true),
        );
      }
    } catch (_) {}
  }

  Future<void> disposeListeners() async {
    await _tokenRefreshSub?.cancel();
    await _onMessageSub?.cancel();
    await _onOpenedAppSub?.cancel();
    _tokenRefreshSub = null;
    _onMessageSub = null;
    _onOpenedAppSub = null;
  }

  Future<void> _saveToken(String adminUid, String token) async {
    try {
      await _firestore.collection('admins').doc(adminUid).set(
        {
          'fcmTokens': FieldValue.arrayUnion([token]),
          'lastPushTokenAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );
    } catch (_) {}
  }

  String? _extractTicketId(Map<String, dynamic> data) {
    final actionType = data['actionType'];
    final ticketId = data['ticketId'];
    if (actionType == 'open_ticket' &&
        ticketId is String &&
        ticketId.trim().isNotEmpty) {
      return ticketId.trim();
    }
    return null;
  }
}
