import '../data/default_law_explanations.dart';
import '../models/feedback_ticket.dart';
import '../models/law_explanation.dart';
import '../models/notification_campaign.dart';
import '../models/sync_manifest.dart';
import '../models/tax_parameters.dart';

/// Ukázková česká data pro offline prohlížení před vytvořením Firebase projektu.
class DemoSeedData {
  DemoSeedData._();

  static final SyncManifest manifest = SyncManifest(
    lawExplanationsVersion: 4,
    taxParametersVersion: 2,
    lastUpdatedAt: DateTime.now().subtract(const Duration(hours: 3)),
  );

  static final List<FeedbackTicket> tickets = [
    FeedbackTicket(
      id: 'tkt_001',
      title: 'Špatný výpočet čisté mzdy u DPP nad 10 500 Kč',
      category: 'Chyba v aplikaci',
      description:
          'Při zadání 250 Kč/hod a 50 hodinách se mi zobrazuje odpočet pojistného, i když jsem student.',
      createdAt: DateTime.now().subtract(const Duration(hours: 5)),
      updatedAt: DateTime.now().subtract(const Duration(hours: 2)),
      status: TicketStatus.submitted,
      userEmail: null,
      includeDiagnostics: true,
      diagnosticsData: const {
        'appVersion': '1.4.2+18',
        'os': 'Android 15',
        'device': 'Pixel 8a',
      },
      fcmToken: 'demo_fcm_token_001',
      messages: [
        TicketMessage(
          id: 'm_1',
          sender: TicketMessageSender.user,
          senderName: 'Uživatel',
          text:
              'Dobrý den, prosím o kontrolu, zda student platí sociální a zdravotní u DPP nad limit.',
          timestamp: DateTime.now().subtract(const Duration(hours: 5)),
        ),
      ],
    ),
    FeedbackTicket(
      id: 'tkt_002',
      title: 'Nesrovnalost u konkurenční doložky na brigádě',
      category: 'Právní nesrovnalost',
      description:
          'Zaměstnavatel chce dát do DPP konkurenční doložku bez finanční kompenzace. Je to platné?',
      createdAt: DateTime.now().subtract(const Duration(days: 1, hours: 4)),
      updatedAt: DateTime.now().subtract(const Duration(hours: 8)),
      status: TicketStatus.inProgress,
      userEmail: 'jana.novakova@example.cz',
      includeDiagnostics: false,
      adminNote: 'Doplnit i do vysvětlivky ke konkurenční doložce (§ 310 ZP).',
      fcmToken: 'demo_fcm_token_002',
      messages: [
        TicketMessage(
          id: 'm_2',
          sender: TicketMessageSender.system,
          senderName: 'Systém',
          text: 'Stav hlášení změněn na „V řešení“',
          timestamp: DateTime.now().subtract(const Duration(hours: 9)),
        ),
        TicketMessage(
          id: 'm_3',
          sender: TicketMessageSender.admin,
          senderName: 'Admin',
          text:
              'Dobrý den, konkurenční doložku nelze sjednat u DPP ani DPČ a u HPP vyžaduje minimálně 50 % průměrného výdělku.',
          timestamp: DateTime.now().subtract(const Duration(hours: 8)),
        ),
      ],
    ),
    FeedbackTicket(
      id: 'tkt_003',
      title: 'Návrh na export záznamu směn do PDF',
      category: 'Návrh na zlepšení',
      description:
          'Bylo by skvělé mít na konci měsíce možnost vyexportovat přehled hodin do PDF pro šéfa.',
      createdAt: DateTime.now().subtract(const Duration(days: 4)),
      updatedAt: DateTime.now().subtract(const Duration(days: 3)),
      status: TicketStatus.resolved,
      userEmail: null,
      includeDiagnostics: true,
      diagnosticsData: const {
        'appVersion': '1.4.1+17',
        'os': 'iOS 18.2',
        'device': 'iPhone 15',
      },
      messages: const [],
    ),
  ];

  static final List<LawExplanation> explanations = kDefaultLawExplanations;

  static final TaxParameters taxParameters = TaxParameters.defaults().copyWith(
    version: 2,
    changeNote: 'Aktualizace limitu DPP a DPČ pro rok 2026',
  );

  static final List<TaxParameters> taxHistory = [
    TaxParameters.defaults().copyWith(
      dppThreshold: 10000.0,
      dpcThreshold: 4000.0,
      version: 1,
      updatedAt: DateTime.now().subtract(const Duration(days: 120)),
      changeNote: 'Původní sazby 2025',
    ),
  ];

  static final List<NotificationCampaign> campaigns = [
    NotificationCampaign(
      id: 'cmp_001',
      title: 'Nové sazby kalkulačky 2026',
      body:
          'Aktualizovali jsme limity odvodů pro DPP a DPČ. Otevřete aplikaci pro stažení nových parametrů.',
      topic: NotificationTopic.calculatorUpdates,
      actionType: NotificationActionType.openCalculator,
      sentAt: DateTime.now().subtract(const Duration(days: 6)),
      sentByUid: 'demo-admin',
      status: NotificationCampaignStatus.sent,
    ),
  ];
}
