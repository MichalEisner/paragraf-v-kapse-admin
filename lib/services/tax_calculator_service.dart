import 'dart:math' as math;

import '../models/tax_parameters.dart';

enum ContractType {
  dpp('DPP', 'Dohoda o provedení práce'),
  dpc('DPČ', 'Dohoda o pracovní činnosti'),
  hpp('HPP', 'Hlavní pracovní poměr');

  const ContractType(this.shortLabel, this.fullLabel);
  final String shortLabel;
  final String fullLabel;
}

class TaxSimulationInput {
  const TaxSimulationInput({
    required this.contractType,
    required this.grossWage,
    this.hasPinkDeclaration = true,
    this.isStudentUnder26 = false,
    this.childrenCount = 0,
    this.disabilityLevel = 0,
    this.hasZtp = false,
  });

  final ContractType contractType;
  final double grossWage;
  final bool hasPinkDeclaration;
  final bool isStudentUnder26;

  /// Počet vyživovaných dětí (0..3+).
  final int childrenCount;

  /// 0 = žádná, 1 = 1./2. stupeň, 2 = 3. stupeň.
  final int disabilityLevel;
  final bool hasZtp;
}

class TaxSimulationResult {
  const TaxSimulationResult({
    required this.grossWage,
    required this.socialInsurance,
    required this.healthInsurance,
    required this.insuranceApplies,
    required this.taxBase,
    required this.grossTax,
    required this.appliedTaxpayerReliefs,
    required this.taxAfterReliefs,
    required this.childBenefitTotal,
    required this.finalWithheldTax,
    required this.taxBonus,
    required this.netWage,
  });

  final double grossWage;
  final double socialInsurance;
  final double healthInsurance;
  final bool insuranceApplies;
  final double taxBase;
  final double grossTax;
  final double appliedTaxpayerReliefs;
  final double taxAfterReliefs;
  final double childBenefitTotal;
  final double finalWithheldTax;
  final double taxBonus;
  final double netWage;
}

/// Čistá kalkulačka pro kontrolní simulaci zadaných sazeb v [TaxParameters].
class TaxCalculatorService {
  const TaxCalculatorService();

  TaxSimulationResult simulate(
    TaxParameters params,
    TaxSimulationInput input,
  ) {
    final gross = math.max(0.0, input.grossWage);

    // Zjištění povinnosti odvodů podle typu smlouvy a limitů
    final bool insuranceApplies;
    switch (input.contractType) {
      case ContractType.dpp:
        insuranceApplies = gross > params.dppThreshold;
      case ContractType.dpc:
        insuranceApplies = gross >= params.dpcThreshold && gross > 0;
      case ContractType.hpp:
        insuranceApplies = gross > 0;
    }

    final socialInsurance = insuranceApplies
        ? (gross * params.socialInsuranceRate).roundToDouble()
        : 0.0;
    final healthInsurance = insuranceApplies
        ? (gross * params.healthInsuranceRate).roundToDouble()
        : 0.0;

    // Základ daně zaokrouhlený na stokoruny nahoru (český ZDP pro zálohovou daň)
    final taxBase = gross <= 0 ? 0.0 : (gross / 100).ceil() * 100.0;
    final grossTax = (taxBase * params.taxRate).roundToDouble();

    // Slevy na poplatníka se uplatní pouze při podepsaném prohlášení („růžový papír“).
    double reliefs = 0;
    if (input.hasPinkDeclaration) {
      reliefs += params.basicTaxRelief;
      if (input.disabilityLevel == 1) {
        reliefs += params.disability12Relief;
      } else if (input.disabilityLevel == 2) {
        reliefs += params.disability3Relief;
      }
      if (input.hasZtp) {
        reliefs += params.ztpRelief;
      }
    }

    final appliedReliefs = math.min(grossTax, reliefs);
    final taxAfterReliefs = math.max(0.0, grossTax - appliedReliefs);

    // Daňové zvýhodnění na děti (možné pouze s prohlášením poplatníka).
    double childBenefit = 0;
    if (input.hasPinkDeclaration && input.childrenCount > 0) {
      if (input.childrenCount >= 1) childBenefit += params.child1Relief;
      if (input.childrenCount >= 2) childBenefit += params.child2Relief;
      if (input.childrenCount >= 3) {
        childBenefit += (input.childrenCount - 2) * params.child3PlusRelief;
      }
    }

    final diff = taxAfterReliefs - childBenefit;
    final finalWithheldTax = diff > 0 ? diff : 0.0;
    final taxBonus = diff < 0 ? diff.abs() : 0.0;

    final netWage = math.max(
      0.0,
      gross - socialInsurance - healthInsurance - finalWithheldTax + taxBonus,
    );

    return TaxSimulationResult(
      grossWage: gross,
      socialInsurance: socialInsurance,
      healthInsurance: healthInsurance,
      insuranceApplies: insuranceApplies,
      taxBase: taxBase,
      grossTax: grossTax,
      appliedTaxpayerReliefs: appliedReliefs,
      taxAfterReliefs: taxAfterReliefs,
      childBenefitTotal: childBenefit,
      finalWithheldTax: finalWithheldTax,
      taxBonus: taxBonus,
      netWage: netWage,
    );
  }
}
