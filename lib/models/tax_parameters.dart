import 'package:cloud_firestore/cloud_firestore.dart';

import 'firestore_helpers.dart';

/// Parametry daňové a mzdové kalkulačky kompatibilní s klientským `TaxParameters`.
class TaxParameters {
  const TaxParameters({
    required this.dppThreshold,
    required this.dpcThreshold,
    required this.socialInsuranceRate,
    required this.healthInsuranceRate,
    required this.taxRate,
    required this.basicTaxRelief,
    required this.child1Relief,
    required this.child2Relief,
    required this.child3PlusRelief,
    required this.disability12Relief,
    required this.disability3Relief,
    required this.ztpRelief,
    required this.effectiveFrom,
    required this.version,
    required this.updatedAt,
    required this.changeNote,
    this.updatedByUid,
  });

  final double dppThreshold;
  final double dpcThreshold;
  final double socialInsuranceRate;
  final double healthInsuranceRate;
  final double taxRate;
  final double basicTaxRelief;
  final double child1Relief;
  final double child2Relief;
  final double child3PlusRelief;
  final double disability12Relief;
  final double disability3Relief;
  final double ztpRelief;
  final DateTime effectiveFrom;
  final int version;
  final DateTime updatedAt;
  final String changeNote;
  final String? updatedByUid;

  /// Výchozí české zákonné parametry pro předvyplnění při prvním nastavení.
  factory TaxParameters.defaults() {
    final now = DateTime.now();
    return TaxParameters(
      dppThreshold: 10500.0,
      dpcThreshold: 4500.0,
      socialInsuranceRate: 0.071,
      healthInsuranceRate: 0.045,
      taxRate: 0.15,
      basicTaxRelief: 2570.0,
      child1Relief: 1267.0,
      child2Relief: 1860.0,
      child3PlusRelief: 2320.0,
      disability12Relief: 210.0,
      disability3Relief: 420.0,
      ztpRelief: 1345.0,
      effectiveFrom: DateTime(now.year, 1, 1),
      version: 1,
      updatedAt: now,
      changeNote: 'Výchozí konfigurace parametrů',
    );
  }

  /// Kontroluje podezřelé hodnoty (např. zadání 15 místo 0.15).
  List<String> get sanityWarnings {
    final warnings = <String>[];
    if (socialInsuranceRate > 0.5) {
      warnings.add('Sazba sociálního pojištění je neobvykle vysoká (> 50 %).');
    }
    if (healthInsuranceRate > 0.5) {
      warnings.add('Sazba zdravotního pojištění je neobvykle vysoká (> 50 %).');
    }
    if (taxRate > 0.5) {
      warnings.add('Sazba daně z příjmu je neobvykle vysoká (> 50 %).');
    }
    if (dppThreshold < 1000) {
      warnings.add('Limit DPP je nižší než 1 000 Kč.');
    }
    return warnings;
  }

  factory TaxParameters.fromMap(Map<String, dynamic> data) {
    final defaults = TaxParameters.defaults();
    return TaxParameters(
      dppThreshold: parseDouble(data['dppThreshold'], fallback: defaults.dppThreshold),
      dpcThreshold: parseDouble(data['dpcThreshold'], fallback: defaults.dpcThreshold),
      socialInsuranceRate: parseDouble(
        data['socialInsuranceRate'],
        fallback: defaults.socialInsuranceRate,
      ),
      healthInsuranceRate: parseDouble(
        data['healthInsuranceRate'],
        fallback: defaults.healthInsuranceRate,
      ),
      taxRate: parseDouble(data['taxRate'], fallback: defaults.taxRate),
      basicTaxRelief:
          parseDouble(data['basicTaxRelief'], fallback: defaults.basicTaxRelief),
      child1Relief: parseDouble(data['child1Relief'], fallback: defaults.child1Relief),
      child2Relief: parseDouble(data['child2Relief'], fallback: defaults.child2Relief),
      child3PlusRelief:
          parseDouble(data['child3PlusRelief'], fallback: defaults.child3PlusRelief),
      disability12Relief: parseDouble(
        data['disability12Relief'],
        fallback: defaults.disability12Relief,
      ),
      disability3Relief:
          parseDouble(data['disability3Relief'], fallback: defaults.disability3Relief),
      ztpRelief: parseDouble(data['ztpRelief'], fallback: defaults.ztpRelief),
      effectiveFrom:
          parseFlexibleDateTime(data['effectiveFrom']) ?? defaults.effectiveFrom,
      version: parseInt(data['version'], fallback: 1),
      updatedAt: parseFlexibleDateTime(data['updatedAt']) ?? defaults.updatedAt,
      changeNote: (data['changeNote'] as String?) ?? '',
      updatedByUid: data['updatedByUid'] as String?,
    );
  }

  Map<String, dynamic> toMap({bool useTimestamp = true}) {
    return {
      'dppThreshold': dppThreshold,
      'dpcThreshold': dpcThreshold,
      'socialInsuranceRate': socialInsuranceRate,
      'healthInsuranceRate': healthInsuranceRate,
      'taxRate': taxRate,
      'basicTaxRelief': basicTaxRelief,
      'child1Relief': child1Relief,
      'child2Relief': child2Relief,
      'child3PlusRelief': child3PlusRelief,
      'disability12Relief': disability12Relief,
      'disability3Relief': disability3Relief,
      'ztpRelief': ztpRelief,
      'effectiveFrom': useTimestamp
          ? Timestamp.fromDate(effectiveFrom)
          : effectiveFrom.toIso8601String(),
      'version': version,
      'updatedAt':
          useTimestamp ? Timestamp.fromDate(updatedAt) : updatedAt.toIso8601String(),
      'changeNote': changeNote,
      if (updatedByUid != null) 'updatedByUid': updatedByUid,
    };
  }

  TaxParameters copyWith({
    double? dppThreshold,
    double? dpcThreshold,
    double? socialInsuranceRate,
    double? healthInsuranceRate,
    double? taxRate,
    double? basicTaxRelief,
    double? child1Relief,
    double? child2Relief,
    double? child3PlusRelief,
    double? disability12Relief,
    double? disability3Relief,
    double? ztpRelief,
    DateTime? effectiveFrom,
    int? version,
    DateTime? updatedAt,
    String? changeNote,
    String? updatedByUid,
  }) {
    return TaxParameters(
      dppThreshold: dppThreshold ?? this.dppThreshold,
      dpcThreshold: dpcThreshold ?? this.dpcThreshold,
      socialInsuranceRate: socialInsuranceRate ?? this.socialInsuranceRate,
      healthInsuranceRate: healthInsuranceRate ?? this.healthInsuranceRate,
      taxRate: taxRate ?? this.taxRate,
      basicTaxRelief: basicTaxRelief ?? this.basicTaxRelief,
      child1Relief: child1Relief ?? this.child1Relief,
      child2Relief: child2Relief ?? this.child2Relief,
      child3PlusRelief: child3PlusRelief ?? this.child3PlusRelief,
      disability12Relief: disability12Relief ?? this.disability12Relief,
      disability3Relief: disability3Relief ?? this.disability3Relief,
      ztpRelief: ztpRelief ?? this.ztpRelief,
      effectiveFrom: effectiveFrom ?? this.effectiveFrom,
      version: version ?? this.version,
      updatedAt: updatedAt ?? this.updatedAt,
      changeNote: changeNote ?? this.changeNote,
      updatedByUid: updatedByUid ?? this.updatedByUid,
    );
  }
}
