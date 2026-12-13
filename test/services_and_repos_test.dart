import 'package:flutter_test/flutter_test.dart';
import 'package:paragraf_v_kapse_admin/models/feedback_ticket.dart';
import 'package:paragraf_v_kapse_admin/models/law_explanation.dart';
import 'package:paragraf_v_kapse_admin/models/tax_parameters.dart';
import 'package:paragraf_v_kapse_admin/repositories/law_explanation_repository.dart';
import 'package:paragraf_v_kapse_admin/repositories/tax_parameters_repository.dart';
import 'package:paragraf_v_kapse_admin/repositories/ticket_repository.dart';
import 'package:paragraf_v_kapse_admin/services/tax_calculator_service.dart';

void main() {
  group('TaxCalculatorService', () {
    const calc = TaxCalculatorService();
    final params = TaxParameters.defaults();

    test('DPP under threshold has zero social and health insurance', () {
      final res = calc.simulate(
        params,
        const TaxSimulationInput(
          contractType: ContractType.dpp,
          grossWage: 10000,
          hasPinkDeclaration: true,
        ),
      );
      expect(res.insuranceApplies, isFalse);
      expect(res.socialInsurance, 0);
      expect(res.healthInsurance, 0);
      expect(res.finalWithheldTax, 0);
      expect(res.netWage, 10000);
    });

    test('DPP over threshold deducts social and health insurance', () {
      final res = calc.simulate(
        params,
        const TaxSimulationInput(
          contractType: ContractType.dpp,
          grossWage: 20000,
          hasPinkDeclaration: true,
        ),
      );
      expect(res.insuranceApplies, isTrue);
      expect(res.socialInsurance, 1420); // 20000 * 0.071
      expect(res.healthInsurance, 900); // 20000 * 0.045
      expect(res.grossTax, 3000); // 20000 * 0.15
      expect(res.finalWithheldTax, 430); // 3000 - 2570
      expect(res.netWage, 17250);
    });

    test('HPP with 2 children yields tax bonus when relief exceeds tax', () {
      final res = calc.simulate(
        params,
        const TaxSimulationInput(
          contractType: ContractType.hpp,
          grossWage: 25000,
          hasPinkDeclaration: true,
          childrenCount: 2,
        ),
      );
      expect(res.insuranceApplies, isTrue);
      expect(res.childBenefitTotal, 1267 + 1860);
      expect(res.taxBonus, greaterThan(0));
      expect(res.finalWithheldTax, 0);
    });
  });

  group('Demo repositories version & workflow behavior', () {
    test('DemoLawExplanationRepository bumps manifest only for published changes', () async {
      final bumps = <int>[];
      final repo = DemoLawExplanationRepository(onManifestBump: bumps.add);
      final initialVer = repo.currentManifestVersion;

      final draft = LawExplanation(
        id: 'novy_koncept',
        title: 'Koncept',
        statuteRef: '§ 1 ZP',
        shortStatute: '§ 1 ZP',
        category: 'Povinné náležitosti',
        practicalMeaning: 'Výklad',
        employerTrick: '',
        fullStatuteText: '',
        videoTitle: '',
        videoDuration: '',
        videoThumbnailUrl: '',
        youtubeUrl: '',
        safeClauseSuggestion: '',
        isPublished: false,
        sortOrder: 9,
        version: 1,
        updatedAt: DateTime.now(),
      );

      await repo.saveExplanation(draft, isNew: true);
      expect(repo.currentManifestVersion, initialVer);
      expect(bumps, isEmpty);

      await repo.saveExplanation(draft.copyWith(isPublished: true));
      expect(repo.currentManifestVersion, initialVer + 1);
      expect(bumps, [initialVer + 1]);
    });

    test('DemoTicketRepository appends system message on status update', () async {
      final repo = DemoTicketRepository();
      await repo.updateStatus(
        ticketId: 'tkt_001',
        newStatus: TicketStatus.resolved,
        adminName: 'Tester',
      );
      final msgs = await repo.watchMessages('tkt_001').first;
      expect(
        msgs.any(
          (m) =>
              m.sender == TicketMessageSender.system &&
              m.text.contains('Vyřešeno'),
        ),
        isTrue,
      );
    });

    test('DemoTaxParametersRepository archives previous version on publish', () async {
      var bumpedTo = 0;
      final repo = DemoTaxParametersRepository(
        onManifestBump: (v) => bumpedTo = v,
      );
      final current = await repo.watchCurrent().first;
      await repo.publishNewParameters(
        parameters: current.copyWith(dppThreshold: 11500),
        changeNote: 'Nový limit 2027',
        adminUid: 'admin_1',
      );

      final updated = await repo.watchCurrent().first;
      final history = await repo.watchHistory().first;

      expect(updated.version, current.version + 1);
      expect(updated.dppThreshold, 11500);
      expect(bumpedTo, updated.version);
      expect(history.first.version, current.version);
    });
  });
}
