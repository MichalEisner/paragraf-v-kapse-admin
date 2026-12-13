import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../data/default_law_explanations.dart';
import '../../models/law_explanation.dart';
import '../../state/app_providers.dart';
import '../../widgets/app_card.dart';
import '../../widgets/confirmation_dialog.dart';
import '../../widgets/statute_badge.dart';
import '../../widgets/status_badge.dart';
import 'explanation_editor_screen.dart';
import 'explanation_preview_sheet.dart';

enum _PublishFilter { all, published, draft }

class ExplanationsListScreen extends ConsumerStatefulWidget {
  const ExplanationsListScreen({super.key});

  @override
  ConsumerState<ExplanationsListScreen> createState() =>
      _ExplanationsListScreenState();
}

class _ExplanationsListScreenState
    extends ConsumerState<ExplanationsListScreen> {
  final _searchController = TextEditingController();
  _PublishFilter _filter = _PublishFilter.all;
  String? _selectedCategory;
  bool _reorderMode = false;
  bool _seeding = false;
  List<LawExplanation> _reorderBuffer = [];

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _seedDefaults() async {
    if (_seeding) return;
    final confirmed = await showAppConfirmDialog(
      context,
      title: 'Nahrát výchozí vysvětlivky?',
      message:
          'Zkontroluje se všech ${kDefaultLawExplanations.length} výchozích vysvětlivek z klientské aplikace. Zapíšou se pouze ty, které v databázi zatím chybí – již upravené texty zůstanou beze změny.',
      confirmLabel: 'Nahrát chybějící',
    );
    if (!confirmed) return;

    setState(() => _seeding = true);
    try {
      final added = await ref
          .read(lawExplanationRepositoryProvider)
          .seedDefaultExplanations(kDefaultLawExplanations);
      if (!mounted) return;
      final msg = added > 0
          ? 'Nahráno $added výchozích vysvětlivek. Verze synchronizace byla navýšena.'
          : 'Všech ${kDefaultLawExplanations.length} výchozích vysvětlivek už v databázi existuje.';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Import výchozích vysvětlivek selhal: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _seeding = false);
    }
  }

  Future<void> _saveOrder() async {
    await ref
        .read(lawExplanationRepositoryProvider)
        .reorderExplanations(_reorderBuffer);
    if (mounted) {
      setState(() => _reorderMode = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Pořadí paragrafů uloženo a synchronizační manifest aktualizován.',
          ),
        ),
      );
    }
  }

  Future<void> _togglePublished(LawExplanation item, bool newValue) async {
    try {
      await ref
          .read(lawExplanationRepositoryProvider)
          .togglePublished(item, newValue);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              newValue
                  ? '„${item.title}“ publikováno – klienti si stáhnou novou verzi.'
                  : '„${item.title}“ skryto (Koncept) – synchronizační verze navýšena.',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Nepodařilo se změnit stav publikace: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final explanationsAsync = ref.watch(explanationsStreamProvider);
    final manifestAsync = ref.watch(syncManifestProvider);
    final manifestVersion =
        manifestAsync.valueOrNull?.lawExplanationsVersion ?? 0;

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: _reorderMode
          ? null
          : FloatingActionButton.extended(
              onPressed: () {
                final count = explanationsAsync.valueOrNull?.length ?? 0;
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) =>
                        ExplanationEditorScreen(defaultSortOrder: count),
                  ),
                );
              },
              backgroundColor: palette.primaryDeep,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Přidat paragraf'),
            ),
      body: Column(
        children: [
          Container(
            color: palette.card,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Horní lišta: aktuální verze z sync_manifest + akce Seed a Pořadí
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.sync_rounded,
                          size: 16,
                          color: palette.secondary,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Publikovaná verze:',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        const SizedBox(width: 6),
                        StatuteBadge(
                          text: 'v$manifestVersion',
                          highlighted: true,
                        ),
                      ],
                    ),
                    if (!_reorderMode)
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          OutlinedButton.icon(
                            onPressed: _seeding ? null : _seedDefaults,
                            icon: _seeding
                                ? const SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(
                                    Icons.download_for_offline_outlined,
                                    size: 18,
                                  ),
                            label: const Text('Nahrát výchozí'),
                          ),
                          OutlinedButton.icon(
                            onPressed: () {
                              final list = explanationsAsync.valueOrNull ?? [];
                              setState(() {
                                _reorderBuffer = List.of(list);
                                _reorderMode = true;
                              });
                            },
                            icon: const Icon(Icons.swap_vert_rounded, size: 18),
                            label: const Text('Pořadí'),
                          ),
                        ],
                      )
                    else
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          TextButton(
                            onPressed: () =>
                                setState(() => _reorderMode = false),
                            child: const Text('Zrušit'),
                          ),
                          const SizedBox(width: 6),
                          FilledButton(
                            onPressed: _saveOrder,
                            child: const Text('Uložit pořadí'),
                          ),
                        ],
                      ),
                  ],
                ),
                if (!_reorderMode) ...[
                  const SizedBox(height: 10),
                  TextField(
                    controller: _searchController,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      hintText: 'Hledat podle názvu, § citace nebo ID…',
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffixIcon: _searchController.text.isNotEmpty
                          ? IconButton(
                              onPressed: () {
                                _searchController.clear();
                                setState(() {});
                              },
                              icon: const Icon(Icons.clear_rounded),
                            )
                          : null,
                    ),
                  ),
                  const SizedBox(height: 10),
                  // Filtr kategorií kompatibilní s klientskou aplikací
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        FilterChip(
                          label: const Text('Všechny kategorie'),
                          selected: _selectedCategory == null,
                          onSelected: (_) =>
                              setState(() => _selectedCategory = null),
                        ),
                        const SizedBox(width: 8),
                        for (final cat
                            in LawExplanation.defaultCategories) ...[
                          FilterChip(
                            label: Text(cat),
                            selected: _selectedCategory == cat,
                            onSelected: (_) => setState(
                              () => _selectedCategory =
                                  _selectedCategory == cat ? null : cat,
                            ),
                          ),
                          const SizedBox(width: 8),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  // Filtr stavu publikace
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        ChoiceChip(
                          label: const Text('Vše'),
                          selected: _filter == _PublishFilter.all,
                          onSelected: (_) =>
                              setState(() => _filter = _PublishFilter.all),
                        ),
                        const SizedBox(width: 8),
                        ChoiceChip(
                          label: const Text('Publikováno'),
                          selected: _filter == _PublishFilter.published,
                          onSelected: (_) => setState(
                            () => _filter = _PublishFilter.published,
                          ),
                        ),
                        const SizedBox(width: 8),
                        ChoiceChip(
                          label: const Text('Koncepty'),
                          selected: _filter == _PublishFilter.draft,
                          onSelected: (_) =>
                              setState(() => _filter = _PublishFilter.draft),
                        ),
                      ],
                    ),
                  ),
                ] else ...[
                  const SizedBox(height: 8),
                  Text(
                    'Přetažením položek upravte pořadí (sortOrder) zobrazované v uživatelské aplikaci.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ],
            ),
          ),
          Divider(height: 1, color: palette.border),
          Expanded(
            child: explanationsAsync.when(
              data: (items) {
                if (items.isEmpty) {
                  return Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(24),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 420),
                        child: AppCard(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 56,
                                height: 56,
                                decoration: BoxDecoration(
                                  color: palette.primarySoft,
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  Icons.menu_book_rounded,
                                  color: palette.primary,
                                  size: 28,
                                ),
                              ),
                              const SizedBox(height: 14),
                              Text(
                                'Zatím žádné vysvětlivky v databázi',
                                style:
                                    Theme.of(context).textTheme.headlineSmall,
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Nahrajte jedním kliknutím všech ${kDefaultLawExplanations.length} výchozích právních vysvětlivek z uživatelské aplikace a upravujte je kdykoliv online.',
                                style: Theme.of(context).textTheme.bodySmall,
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 18),
                              SizedBox(
                                width: double.infinity,
                                child: FilledButton.icon(
                                  onPressed: _seeding ? null : _seedDefaults,
                                  icon: const Icon(
                                    Icons.download_for_offline_rounded,
                                  ),
                                  label: Text(
                                    _seeding
                                        ? 'Nahrávám…'
                                        : 'Nahrát výchozí vysvětlivky',
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }

                if (_reorderMode) {
                  return ReorderableListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: _reorderBuffer.length,
                    onReorderItem: (oldIndex, newIndex) {
                      setState(() {
                        final moved = _reorderBuffer.removeAt(oldIndex);
                        _reorderBuffer.insert(newIndex, moved);
                      });
                    },
                    itemBuilder: (context, index) {
                      final item = _reorderBuffer[index];
                      return Padding(
                        key: ValueKey(item.id),
                        padding: const EdgeInsets.only(bottom: 10),
                        child: AppCard(
                          child: Row(
                            children: [
                              const Icon(Icons.drag_handle_rounded),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.title,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium,
                                    ),
                                    Text(
                                      '${item.shortStatute} • ${item.category}',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                              StatusPill.forPublication(
                                context,
                                item.isPublished,
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  );
                }

                final query = _searchController.text.trim().toLowerCase();
                final filtered = items.where((item) {
                  if (_selectedCategory != null &&
                      item.category != _selectedCategory) {
                    return false;
                  }
                  if (_filter == _PublishFilter.published &&
                      !item.isPublished) {
                    return false;
                  }
                  if (_filter == _PublishFilter.draft && item.isPublished) {
                    return false;
                  }
                  if (query.isNotEmpty) {
                    final hit = item.title.toLowerCase().contains(query) ||
                        item.statuteRef.toLowerCase().contains(query) ||
                        item.shortStatute.toLowerCase().contains(query) ||
                        item.id.toLowerCase().contains(query);
                    if (!hit) return false;
                  }
                  return true;
                }).toList();

                if (filtered.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        'Žádné právní vysvětlivky neodpovídají zvolenému filtru.',
                        style: Theme.of(context).textTheme.bodyMedium,
                        textAlign: TextAlign.center,
                      ),
                    ),
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final item = filtered[index];
                    return AppCard(
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => ExplanationEditorScreen(
                              initialExplanation: item,
                            ),
                          ),
                        );
                      },
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              StatusPill.forPublication(
                                context,
                                item.isPublished,
                              ),
                              const SizedBox(width: 8),
                              if (item.shortStatute.isNotEmpty)
                                Flexible(
                                  child: StatuteBadge(text: item.shortStatute),
                                ),
                              const Spacer(),
                              Text(
                                '#${item.sortOrder + 1} • v${item.version}',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Text(
                            item.title,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '${item.category} • ID: ${item.id}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              if (item.youtubeUrl.isNotEmpty)
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.play_circle_outline_rounded,
                                      size: 16,
                                      color: palette.tertiary,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      item.videoDuration.isNotEmpty
                                          ? item.videoDuration
                                          : 'Video',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(color: palette.tertiary),
                                    ),
                                  ],
                                ),
                              const Spacer(),
                              TextButton.icon(
                                onPressed: () {
                                  showModalBottomSheet<void>(
                                    context: context,
                                    isScrollControlled: true,
                                    useSafeArea: true,
                                    builder: (_) => ExplanationPreviewSheet(
                                      explanation: item,
                                    ),
                                  );
                                },
                                icon: const Icon(
                                  Icons.visibility_outlined,
                                  size: 17,
                                ),
                                label: const Text('Náhled'),
                              ),
                              const SizedBox(width: 4),
                              Tooltip(
                                message: item.isPublished
                                    ? 'Skrýt jako koncept'
                                    : 'Publikovat pro uživatele',
                                child: Switch(
                                  value: item.isPublished,
                                  onChanged: (v) => _togglePublished(item, v),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: AppCard(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.lock_reset_rounded,
                          size: 36,
                          color: palette.danger,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'Nepodařilo se načíst vysvětlivky',
                          style: Theme.of(context).textTheme.titleMedium,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '$e',
                          style: Theme.of(context).textTheme.bodySmall,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 14),
                        FilledButton.icon(
                          onPressed: () => refreshAdminDataStreams(ref),
                          icon: const Icon(Icons.refresh_rounded),
                          label: const Text('Obnovit oprávnění a zkusit znovu'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
