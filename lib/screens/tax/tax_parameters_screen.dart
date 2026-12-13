import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/validators.dart';
import '../../models/tax_parameters.dart';
import '../../services/tax_calculator_service.dart';
import '../../state/app_providers.dart';
import '../../widgets/app_card.dart';
import '../../widgets/confirmation_dialog.dart';
import '../../widgets/metric_hero_card.dart';
import '../../widgets/statute_badge.dart';
import 'tax_history_sheet.dart';

class TaxParametersScreen extends ConsumerStatefulWidget {
  const TaxParametersScreen({super.key, required this.adminUid});

  final String adminUid;

  @override
  ConsumerState<TaxParametersScreen> createState() =>
      _TaxParametersScreenState();
}

class _TaxParametersScreenState extends ConsumerState<TaxParametersScreen> {
  final _formKey = GlobalKey<FormState>();

  final _dppCtrl = TextEditingController();
  final _dpcCtrl = TextEditingController();
  final _socialPctCtrl = TextEditingController();
  final _healthPctCtrl = TextEditingController();
  final _taxPctCtrl = TextEditingController();
  final _basicReliefCtrl = TextEditingController();
  final _child1Ctrl = TextEditingController();
  final _child2Ctrl = TextEditingController();
  final _child3PlusCtrl = TextEditingController();
  final _disability12Ctrl = TextEditingController();
  final _disability3Ctrl = TextEditingController();
  final _ztpCtrl = TextEditingController();
  final _changeNoteCtrl = TextEditingController();
  final _simGrossCtrl = TextEditingController(text: '15000');

  DateTime _effectiveFrom = DateTime.now();
  bool _initialized = false;
  bool _saving = false;

  // Stav vestavěného simulátoru
  ContractType _simContract = ContractType.dpp;
  bool _simPinkDeclaration = true;
  bool _simStudent = false;
  int _simChildren = 0;
  bool _simZtp = false;

  @override
  void dispose() {
    _dppCtrl.dispose();
    _dpcCtrl.dispose();
    _socialPctCtrl.dispose();
    _healthPctCtrl.dispose();
    _taxPctCtrl.dispose();
    _basicReliefCtrl.dispose();
    _child1Ctrl.dispose();
    _child2Ctrl.dispose();
    _child3PlusCtrl.dispose();
    _disability12Ctrl.dispose();
    _disability3Ctrl.dispose();
    _ztpCtrl.dispose();
    _changeNoteCtrl.dispose();
    _simGrossCtrl.dispose();
    super.dispose();
  }

  void _populateFromModel(TaxParameters p) {
    _dppCtrl.text = p.dppThreshold.toStringAsFixed(0);
    _dpcCtrl.text = p.dpcThreshold.toStringAsFixed(0);
    _socialPctCtrl.text = AppFormatters.percentInput(p.socialInsuranceRate);
    _healthPctCtrl.text = AppFormatters.percentInput(p.healthInsuranceRate);
    _taxPctCtrl.text = AppFormatters.percentInput(p.taxRate);
    _basicReliefCtrl.text = p.basicTaxRelief.toStringAsFixed(0);
    _child1Ctrl.text = p.child1Relief.toStringAsFixed(0);
    _child2Ctrl.text = p.child2Relief.toStringAsFixed(0);
    _child3PlusCtrl.text = p.child3PlusRelief.toStringAsFixed(0);
    _disability12Ctrl.text = p.disability12Relief.toStringAsFixed(0);
    _disability3Ctrl.text = p.disability3Relief.toStringAsFixed(0);
    _ztpCtrl.text = p.ztpRelief.toStringAsFixed(0);
    _effectiveFrom = p.effectiveFrom;
  }

  double _parseDoubleOr(TextEditingController c, double fallback) {
    return AppValidators.parseFlexibleDouble(c.text) ?? fallback;
  }

  TaxParameters _buildDraftParams(TaxParameters current) {
    return TaxParameters(
      dppThreshold: _parseDoubleOr(_dppCtrl, current.dppThreshold),
      dpcThreshold: _parseDoubleOr(_dpcCtrl, current.dpcThreshold),
      socialInsuranceRate:
          _parseDoubleOr(_socialPctCtrl, current.socialInsuranceRate * 100) /
              100.0,
      healthInsuranceRate:
          _parseDoubleOr(_healthPctCtrl, current.healthInsuranceRate * 100) /
              100.0,
      taxRate: _parseDoubleOr(_taxPctCtrl, current.taxRate * 100) / 100.0,
      basicTaxRelief: _parseDoubleOr(_basicReliefCtrl, current.basicTaxRelief),
      child1Relief: _parseDoubleOr(_child1Ctrl, current.child1Relief),
      child2Relief: _parseDoubleOr(_child2Ctrl, current.child2Relief),
      child3PlusRelief:
          _parseDoubleOr(_child3PlusCtrl, current.child3PlusRelief),
      disability12Relief:
          _parseDoubleOr(_disability12Ctrl, current.disability12Relief),
      disability3Relief:
          _parseDoubleOr(_disability3Ctrl, current.disability3Relief),
      ztpRelief: _parseDoubleOr(_ztpCtrl, current.ztpRelief),
      effectiveFrom: _effectiveFrom,
      version: current.version,
      updatedAt: DateTime.now(),
      changeNote: _changeNoteCtrl.text.trim(),
      updatedByUid: widget.adminUid,
    );
  }

  Future<void> _pickEffectiveDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _effectiveFrom,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
      locale: const Locale('cs', 'CZ'),
    );
    if (picked != null) {
      setState(() => _effectiveFrom = picked);
    }
  }

  Future<void> _publish(TaxParameters current) async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final draft = _buildDraftParams(current);
    final warnings = draft.sanityWarnings;
    final warningBlock = warnings.isEmpty
        ? ''
        : '\n\nUpozornění kontroly:\n• ${warnings.join('\n• ')}';

    final confirmed = await showAppConfirmDialog(
      context,
      title: 'Publikovat nové daňové sazby?',
      message:
          'Aktuální verze v${current.version} bude archivována a všem uživatelům aplikace se po spuštění stáhne nová verze v${current.version + 1}.\n\nPoznámka: ${draft.changeNote}$warningBlock',
      confirmLabel: 'Publikovat sazby',
    );
    if (!confirmed) return;

    setState(() => _saving = true);
    try {
      await ref.read(taxParametersRepositoryProvider).publishNewParameters(
            parameters: draft,
            changeNote: _changeNoteCtrl.text,
            adminUid: widget.adminUid,
          );
      _changeNoteCtrl.clear();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Nové daňové sazby uloženy a synchronizační manifest aktualizován.',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Chyba ukládání sazeb: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final currentAsync = ref.watch(currentTaxParametersProvider);
    final calculator = ref.watch(taxCalculatorServiceProvider);

    return currentAsync.when(
      data: (current) {
        if (!_initialized) {
          _populateFromModel(current);
          _initialized = true;
        }

        final draft = _buildDraftParams(current);
        final simGross = _parseDoubleOr(_simGrossCtrl, 15000);
        final simResult = calculator.simulate(
          draft,
          TaxSimulationInput(
            contractType: _simContract,
            grossWage: simGross,
            hasPinkDeclaration: _simPinkDeclaration,
            isStudentUnder26: _simStudent,
            childrenCount: _simChildren,
            hasZtp: _simZtp,
          ),
        );
        final warnings = draft.sanityWarnings;

        return Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Hlavička verze + historie
              AppCard(
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              StatuteBadge(
                                text: 'Verze v${current.version}',
                                highlighted: true,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'Platné od ${AppFormatters.date(current.effectiveFrom)}',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            current.changeNote.isEmpty
                                ? 'Bez poznámky ke změně'
                                : current.changeNote,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: () {
                        showModalBottomSheet<void>(
                          context: context,
                          isScrollControlled: true,
                          useSafeArea: true,
                          builder: (_) => const TaxHistorySheet(),
                        );
                      },
                      icon: const Icon(Icons.history_rounded, size: 18),
                      label: const Text('Historie'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              if (warnings.isNotEmpty) ...[
                AccentBanner(
                  title: 'Zkontrolujte zadané sazby',
                  message: warnings.join('\n'),
                  color: palette.warning,
                  backgroundColor: palette.warningSoft,
                  icon: Icons.warning_amber_rounded,
                ),
                const SizedBox(height: 14),
              ],

              // 1. Limity dohod
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '1. Limity odvodů u dohod',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _NumberField(
                            controller: _dppCtrl,
                            label: 'Limit DPP (Kč)',
                            suffix: 'Kč',
                            onChanged: () => setState(() {}),
                            validator: (v) => AppValidators.nonNegativeNumber(
                              v,
                              label: 'Limit DPP',
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _NumberField(
                            controller: _dpcCtrl,
                            label: 'Limit DPČ (Kč)',
                            suffix: 'Kč',
                            onChanged: () => setState(() {}),
                            validator: (v) => AppValidators.nonNegativeNumber(
                              v,
                              label: 'Limit DPČ',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // 2. Sazby odvodů a daně (%)
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '2. Sazby odvodů a daně',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Zadáváte v procentech (např. 7.1 % se uloží jako 0.071).',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 12),
                    _RateField(
                      controller: _socialPctCtrl,
                      label: 'Sociální pojištění',
                      ratioValue: draft.socialInsuranceRate,
                      onChanged: () => setState(() {}),
                    ),
                    const SizedBox(height: 10),
                    _RateField(
                      controller: _healthPctCtrl,
                      label: 'Zdravotní pojištění',
                      ratioValue: draft.healthInsuranceRate,
                      onChanged: () => setState(() {}),
                    ),
                    const SizedBox(height: 10),
                    _RateField(
                      controller: _taxPctCtrl,
                      label: 'Zálohová daň z příjmu',
                      ratioValue: draft.taxRate,
                      onChanged: () => setState(() {}),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // 3. Slevy na poplatníka a ZTP/invaliditu
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '3. Slevy na poplatníka a invaliditu (Kč/měs.)',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _NumberField(
                            controller: _basicReliefCtrl,
                            label: 'Základní sleva',
                            suffix: 'Kč',
                            onChanged: () => setState(() {}),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _NumberField(
                            controller: _ztpCtrl,
                            label: 'Průkaz ZTP/P',
                            suffix: 'Kč',
                            onChanged: () => setState(() {}),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: _NumberField(
                            controller: _disability12Ctrl,
                            label: 'Invalidita 1./2. st.',
                            suffix: 'Kč',
                            onChanged: () => setState(() {}),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _NumberField(
                            controller: _disability3Ctrl,
                            label: 'Invalidita 3. st.',
                            suffix: 'Kč',
                            onChanged: () => setState(() {}),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // 4. Daňové zvýhodnění na děti
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '4. Daňové zvýhodnění na děti (Kč/měs.)',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _NumberField(
                            controller: _child1Ctrl,
                            label: '1. dítě',
                            suffix: 'Kč',
                            onChanged: () => setState(() {}),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _NumberField(
                            controller: _child2Ctrl,
                            label: '2. dítě',
                            suffix: 'Kč',
                            onChanged: () => setState(() {}),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _NumberField(
                            controller: _child3PlusCtrl,
                            label: '3.+ dítě',
                            suffix: 'Kč',
                            onChanged: () => setState(() {}),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // 5. Vestavěný simulátor / kontrolní výpočet
              AppCard(
                borderColor: palette.primary.withValues(alpha: 0.35),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.calculate_outlined,
                          color: palette.primary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Kontrolní simulátor výpočtu',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                        const StatuteBadge(text: 'LIVE NÁHLED'),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Ověřte čistou mzdu se zadanými hodnotami ještě před publikací.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 12),
                    SegmentedButton<ContractType>(
                      segments: [
                        for (final ct in ContractType.values)
                          ButtonSegment(
                            value: ct,
                            label: Text(ct.shortLabel),
                          ),
                      ],
                      selected: {_simContract},
                      onSelectionChanged: (sel) {
                        setState(() => _simContract = sel.first);
                      },
                    ),
                    const SizedBox(height: 12),
                    _NumberField(
                      controller: _simGrossCtrl,
                      label: 'Testovací hrubá měsíční mzda / odměna',
                      suffix: 'Kč',
                      onChanged: () => setState(() {}),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final preset in [8000, 11000, 35000])
                          ActionChip(
                            label: Text(AppFormatters.currency(preset)),
                            onPressed: () {
                              setState(() {
                                _simGrossCtrl.text = preset.toString();
                              });
                            },
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    SwitchListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Růžové prohlášení poplatníka'),
                      value: _simPinkDeclaration,
                      onChanged: (v) =>
                          setState(() => _simPinkDeclaration = v),
                    ),
                    SwitchListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Student do 26 let'),
                      value: _simStudent,
                      onChanged: (v) => setState(() => _simStudent = v),
                    ),
                    SwitchListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Průkaz ZTP/P'),
                      value: _simZtp,
                      onChanged: (v) => setState(() => _simZtp = v),
                    ),
                    Row(
                      children: [
                        const Expanded(child: Text('Vyživované děti')),
                        SegmentedButton<int>(
                          segments: const [
                            ButtonSegment(value: 0, label: Text('0')),
                            ButtonSegment(value: 1, label: Text('1')),
                            ButtonSegment(value: 2, label: Text('2')),
                            ButtonSegment(value: 3, label: Text('3')),
                          ],
                          selected: {_simChildren},
                          onSelectionChanged: (sel) =>
                              setState(() => _simChildren = sel.first),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    MetricHeroCard(
                      eyebrow: 'Čistý výdělek na účet (simulace)',
                      value: AppFormatters.currency(simResult.netWage),
                      badgeText: '${_simContract.shortLabel} režim',
                      subtitle: simResult.insuranceApplies
                          ? 'Nad limitem: strhává se sociální i zdravotní pojištění.'
                          : 'Pod limitem: bez odvodů sociálního a zdravotního pojištění.',
                    ),
                    const SizedBox(height: 12),
                    _SimBreakdownRow(
                      label: 'Hrubá mzda / odměna',
                      value: AppFormatters.currency(simResult.grossWage),
                    ),
                    _SimBreakdownRow(
                      label:
                          'Sociální pojištění (${AppFormatters.percentFromRatio(draft.socialInsuranceRate)})',
                      value: AppFormatters.currency(simResult.socialInsurance),
                    ),
                    _SimBreakdownRow(
                      label:
                          'Zdravotní pojištění (${AppFormatters.percentFromRatio(draft.healthInsuranceRate)})',
                      value: AppFormatters.currency(simResult.healthInsurance),
                    ),
                    _SimBreakdownRow(
                      label:
                          'Zálohová daň (${AppFormatters.percentFromRatio(draft.taxRate)})',
                      value: AppFormatters.currency(simResult.grossTax),
                    ),
                    if (simResult.appliedTaxpayerReliefs > 0)
                      _SimBreakdownRow(
                        label: 'Uplatněné slevy na poplatníka',
                        value:
                            '-${AppFormatters.currency(simResult.appliedTaxpayerReliefs)}',
                        valueColor: palette.secondary,
                      ),
                    if (simResult.childBenefitTotal > 0)
                      _SimBreakdownRow(
                        label: 'Zvýhodnění na děti',
                        value:
                            '-${AppFormatters.currency(simResult.childBenefitTotal)}',
                        valueColor: palette.secondary,
                      ),
                    _SimBreakdownRow(
                      label: 'Výsledná sražená daň',
                      value: AppFormatters.currency(simResult.finalWithheldTax),
                      isBold: true,
                    ),
                    if (simResult.taxBonus > 0)
                      _SimBreakdownRow(
                        label: 'Daňový bonus (doplatek)',
                        value: '+${AppFormatters.currency(simResult.taxBonus)}',
                        valueColor: palette.secondary,
                        isBold: true,
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // 6. Platnost od a povinná poznámka ke změně
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Publikace nové verze',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 10),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.event_available_rounded),
                      title: const Text('Platnost sazeb od'),
                      subtitle: Text(AppFormatters.date(_effectiveFrom)),
                      trailing: TextButton(
                        onPressed: _pickEffectiveDate,
                        child: const Text('Změnit datum'),
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _changeNoteCtrl,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Důvod / poznámka změny *',
                        hintText:
                            'např. Zákonná úprava limitu DPP od 1. 1. 2027',
                      ),
                      validator: (v) => AppValidators.requiredText(
                        v,
                        label: 'Poznámka ke změně',
                      ),
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _saving ? null : () => _publish(current),
                        icon: const Icon(Icons.publish_rounded),
                        label: Text(
                          _saving
                              ? 'Ukládám…'
                              : 'Publikovat novou verzi sazeb',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Chyba načítání sazeb: $e')),
    );
  }
}

class _NumberField extends StatelessWidget {
  const _NumberField({
    required this.controller,
    required this.label,
    required this.suffix,
    required this.onChanged,
    this.validator,
  });

  final TextEditingController controller;
  final String label;
  final String suffix;
  final VoidCallback onChanged;
  final String? Function(String?)? validator;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      onChanged: (_) => onChanged(),
      style: AppTypography.tabularNumber(
        Theme.of(context).textTheme.bodyLarge!,
      ),
      decoration: InputDecoration(
        labelText: label,
        suffixText: suffix,
      ),
      validator: validator ??
          (v) => AppValidators.nonNegativeNumber(v, label: label),
    );
  }
}

class _RateField extends StatelessWidget {
  const _RateField({
    required this.controller,
    required this.label,
    required this.ratioValue,
    required this.onChanged,
  });

  final TextEditingController controller;
  final String label;
  final double ratioValue;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      onChanged: (_) => onChanged(),
      style: AppTypography.tabularNumber(
        Theme.of(context).textTheme.bodyLarge!,
      ),
      decoration: InputDecoration(
        labelText: '$label (%)',
        suffixText: '%',
        helperText: 'Uloženo v DB jako ${ratioValue.toStringAsFixed(4)}',
      ),
      validator: (v) => AppValidators.percentRate(v, label: label),
    );
  }
}

class _SimBreakdownRow extends StatelessWidget {
  const _SimBreakdownRow({
    required this.label,
    required this.value,
    this.valueColor,
    this.isBold = false,
  });

  final String label;
  final String value;
  final Color? valueColor;
  final bool isBold;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodyMedium?.copyWith(
          fontWeight: isBold ? FontWeight.w700 : FontWeight.w400,
        );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(child: Text(label, style: style)),
          Text(
            value,
            style: AppTypography.tabularNumber(
              style!.copyWith(
                color: valueColor ?? context.palette.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
