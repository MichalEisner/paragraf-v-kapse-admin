import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/feedback_ticket.dart';
import '../models/law_explanation.dart';
import '../models/notification_campaign.dart';
import '../models/sync_manifest.dart';
import '../models/tax_parameters.dart';
import '../repositories/dashboard_repository.dart';
import '../repositories/law_explanation_repository.dart';
import '../repositories/notification_repository.dart';
import '../repositories/tax_parameters_repository.dart';
import '../repositories/ticket_repository.dart';
import '../services/tax_calculator_service.dart';
import 'auth_providers.dart';

// ---------------------------------------------------------------------------
// Repozitáře (přepínají se automaticky mezi Firestore a Ukázkovým režimem)
// ---------------------------------------------------------------------------

final demoDashboardRepoProvider = Provider<DemoDashboardRepository>((ref) {
  return DemoDashboardRepository();
});

final dashboardRepositoryProvider = Provider<DashboardRepository>((ref) {
  if (ref.watch(demoModeProvider) || !ref.watch(firebaseConfiguredProvider)) {
    return ref.watch(demoDashboardRepoProvider);
  }
  return FirestoreDashboardRepository();
});

final ticketRepositoryProvider = Provider<TicketRepository>((ref) {
  if (ref.watch(demoModeProvider) || !ref.watch(firebaseConfiguredProvider)) {
    return DemoTicketRepository();
  }
  return FirestoreTicketRepository();
});

final lawExplanationRepositoryProvider =
    Provider<LawExplanationRepository>((ref) {
  if (ref.watch(demoModeProvider) || !ref.watch(firebaseConfiguredProvider)) {
    final demoDash = ref.watch(demoDashboardRepoProvider);
    return DemoLawExplanationRepository(
      onManifestBump: (v) => demoDash.updateVersion(lawVersion: v),
    );
  }
  return FirestoreLawExplanationRepository();
});

final taxParametersRepositoryProvider =
    Provider<TaxParametersRepository>((ref) {
  if (ref.watch(demoModeProvider) || !ref.watch(firebaseConfiguredProvider)) {
    final demoDash = ref.watch(demoDashboardRepoProvider);
    return DemoTaxParametersRepository(
      onManifestBump: (v) => demoDash.updateVersion(taxVersion: v),
    );
  }
  return FirestoreTaxParametersRepository();
});

final notificationRepositoryProvider = Provider<NotificationRepository>((ref) {
  if (ref.watch(demoModeProvider) || !ref.watch(firebaseConfiguredProvider)) {
    return DemoNotificationRepository();
  }
  return FirestoreNotificationRepository();
});

final taxCalculatorServiceProvider = Provider<TaxCalculatorService>((ref) {
  return const TaxCalculatorService();
});

// ---------------------------------------------------------------------------
// Datové streamy (vázané na ověřené UID admina, aby nikdy nevolaly Firestore
// před přihlášením a po odhlášení/přihlášení se čistě obnovily)
// ---------------------------------------------------------------------------

final _authenticatedAdminUidProvider = Provider<String?>((ref) {
  return ref.watch(authStateProvider.select((s) => s.valueOrNull?.uid));
});

final syncManifestProvider = StreamProvider<SyncManifest>((ref) {
  final uid = ref.watch(_authenticatedAdminUidProvider);
  if (uid == null) return const Stream.empty();
  return ref.watch(dashboardRepositoryProvider).watchSyncManifest();
});

final ticketsStreamProvider = StreamProvider<List<FeedbackTicket>>((ref) {
  final uid = ref.watch(_authenticatedAdminUidProvider);
  if (uid == null) return const Stream.empty();
  return ref.watch(ticketRepositoryProvider).watchTickets();
});

final ticketDetailProvider =
    StreamProvider.family<FeedbackTicket?, String>((ref, ticketId) {
  final uid = ref.watch(_authenticatedAdminUidProvider);
  if (uid == null) return const Stream.empty();
  return ref.watch(ticketRepositoryProvider).watchTicket(ticketId);
});

final ticketMessagesProvider =
    StreamProvider.family<List<TicketMessage>, String>((ref, ticketId) {
  final uid = ref.watch(_authenticatedAdminUidProvider);
  if (uid == null) return const Stream.empty();
  return ref.watch(ticketRepositoryProvider).watchMessages(ticketId);
});

final openTicketsCountProvider = Provider<int>((ref) {
  final tickets = ref.watch(ticketsStreamProvider).valueOrNull ?? const [];
  return tickets.where((t) => t.status.isOpen).length;
});

final explanationsStreamProvider = StreamProvider<List<LawExplanation>>((ref) {
  final uid = ref.watch(_authenticatedAdminUidProvider);
  if (uid == null) return const Stream.empty();
  return ref.watch(lawExplanationRepositoryProvider).watchAll();
});

final currentTaxParametersProvider = StreamProvider<TaxParameters>((ref) {
  final uid = ref.watch(_authenticatedAdminUidProvider);
  if (uid == null) return const Stream.empty();
  return ref.watch(taxParametersRepositoryProvider).watchCurrent();
});

final taxHistoryProvider = StreamProvider<List<TaxParameters>>((ref) {
  final uid = ref.watch(_authenticatedAdminUidProvider);
  if (uid == null) return const Stream.empty();
  return ref.watch(taxParametersRepositoryProvider).watchHistory();
});

final notificationCampaignsProvider =
    StreamProvider<List<NotificationCampaign>>((ref) {
  final uid = ref.watch(_authenticatedAdminUidProvider);
  if (uid == null) return const Stream.empty();
  return ref.watch(notificationRepositoryProvider).watchCampaigns();
});

/// Obnoví Firebase Auth ID token a znovu nastartuje všechny Firestore streamy.
Future<void> refreshAdminDataStreams(WidgetRef ref) async {
  if (!ref.read(demoModeProvider)) {
    await ref.read(authServiceProvider)?.refreshSessionToken();
  }
  ref.invalidate(syncManifestProvider);
  ref.invalidate(ticketsStreamProvider);
  ref.invalidate(explanationsStreamProvider);
  ref.invalidate(currentTaxParametersProvider);
  ref.invalidate(taxHistoryProvider);
  ref.invalidate(notificationCampaignsProvider);
}
