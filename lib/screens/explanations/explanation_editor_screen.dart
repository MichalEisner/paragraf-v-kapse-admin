import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/validators.dart';
import '../../data/default_law_explanations.dart';
import '../../models/law_explanation.dart';
import '../../services/youtube_metadata_service.dart';
import '../../state/app_providers.dart';
import '../../widgets/app_card.dart';
import '../../widgets/confirmation_dialog.dart';
import 'explanation_preview_sheet.dart';

class ExplanationEditorScreen extends ConsumerStatefulWidget {
  const ExplanationEditorScreen({
    super.key,
    this.initialExplanation,
    this.defaultSortOrder = 0,
  });

  final LawExplanation? initialExplanation;
  final int defaultSortOrder;

  @override
  ConsumerState<ExplanationEditorScreen> createState() =>
      _ExplanationEditorScreenState();
}

class _ExplanationEditorScreenState
    extends ConsumerState<ExplanationEditorScreen> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _idCtrl;
  late final TextEditingController _titleCtrl;
  late final TextEditingController _statuteRefCtrl;
  late final TextEditingController _shortStatuteCtrl;
  late final TextEditingController _practicalCtrl;
  late final TextEditingController _trickCtrl;
  late final TextEditingController _fullStatuteCtrl;
  late final TextEditingController _safeClauseCtrl;
  late final TextEditingController _videoTitleCtrl;
  late final TextEditingController _videoDurationCtrl;
  late final TextEditingController _youtubeUrlCtrl;
  late final TextEditingController _thumbnailUrlCtrl;
  late final TextEditingController _sortOrderCtrl;

  late String _category;
  late bool _isPublished;
  bool _saving = false;
  bool _loadingYoutubeMeta = false;
  bool _idManuallyEdited = false;
  final _youtubeService = YoutubeMetadataService();

  bool get _isEditing => widget.initialExplanation != null;

  LawExplanation? get _defaultPreset => _isEditing
      ? findDefaultLawExplanationById(widget.initialExplanation!.id)
      : null;

  @override
  void initState() {
    super.initState();
    final item = widget.initialExplanation;
    _idCtrl = TextEditingController(text: item?.id ?? '');
    _titleCtrl = TextEditingController(text: item?.title ?? '');
    _statuteRefCtrl = TextEditingController(text: item?.statuteRef ?? '');
    _shortStatuteCtrl = TextEditingController(text: item?.shortStatute ?? '');
    _practicalCtrl = TextEditingController(text: item?.practicalMeaning ?? '');
    _trickCtrl = TextEditingController(text: item?.employerTrick ?? '');
    _fullStatuteCtrl = TextEditingController(text: item?.fullStatuteText ?? '');
    _safeClauseCtrl =
        TextEditingController(text: item?.safeClauseSuggestion ?? '');
    _videoTitleCtrl = TextEditingController(text: item?.videoTitle ?? '');
    _videoDurationCtrl = TextEditingController(text: item?.videoDuration ?? '');
    _youtubeUrlCtrl = TextEditingController(text: item?.youtubeUrl ?? '');
    _thumbnailUrlCtrl =
        TextEditingController(text: item?.videoThumbnailUrl ?? '');
    _sortOrderCtrl = TextEditingController(
      text: (item?.sortOrder ?? widget.defaultSortOrder).toString(),
    );

    _category = item?.category ?? LawExplanation.defaultCategories.first;
    _isPublished = item?.isPublished ?? true;
  }

  @override
  void dispose() {
    _idCtrl.dispose();
    _titleCtrl.dispose();
    _statuteRefCtrl.dispose();
    _shortStatuteCtrl.dispose();
    _practicalCtrl.dispose();
    _trickCtrl.dispose();
    _fullStatuteCtrl.dispose();
    _safeClauseCtrl.dispose();
    _videoTitleCtrl.dispose();
    _videoDurationCtrl.dispose();
    _youtubeUrlCtrl.dispose();
    _thumbnailUrlCtrl.dispose();
    _sortOrderCtrl.dispose();
    super.dispose();
  }

  void _onTitleChanged(String value) {
    if (_isEditing || _idManuallyEdited) return;
    _idCtrl.text = AppValidators.generateSlug(value);
  }

  Future<void> _fetchYoutubeMetadata({bool silentIfInvalid = false}) async {
    final url = _youtubeUrlCtrl.text.trim();
    final videoId = AppValidators.extractYoutubeVideoId(url);
    if (videoId == null) {
      if (!silentIfInvalid && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Zadejte přímý odkaz na konkrétní YouTube video (youtube.com/watch?v=... nebo youtu.be/...).',
            ),
          ),
        );
      }
      return;
    }

    if (_loadingYoutubeMeta) return;
    setState(() => _loadingYoutubeMeta = true);

    try {
      final meta = await _youtubeService.fetchMetadata(url);
      if (!mounted) return;
      if (meta == null) {
        if (!silentIfInvalid) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Nepodařilo se načíst údaje o videu z YouTube.'),
            ),
          );
        }
        return;
      }

      setState(() {
        if (meta.title != null && meta.title!.isNotEmpty) {
          _videoTitleCtrl.text = meta.title!;
        }
        if (meta.duration != null && meta.duration!.isNotEmpty) {
          _videoDurationCtrl.text = meta.duration!;
        }
        _thumbnailUrlCtrl.text = meta.thumbnailUrl;
      });

      if (!silentIfInvalid) {
        final filled = <String>[
          if (meta.title != null) 'název',
          if (meta.duration != null) 'délka',
          'náhled',
        ].join(', ');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Z YouTube načteno ($filled). Po uložení se odešle na server.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _loadingYoutubeMeta = false);
    }
  }

  Future<void> _restoreDefaultText() async {
    final preset = _defaultPreset;
    if (preset == null) return;

    final confirmed = await showAppConfirmDialog(
      context,
      title: 'Obnovit výchozí text?',
      message:
          'Všechna textová pole formuláře pro „${preset.id}“ se přepíší původním textem z uživatelské aplikace. Změna se projeví až po kliknutí na Uložit.',
      confirmLabel: 'Obnovit text',
    );
    if (!confirmed) return;

    setState(() {
      _titleCtrl.text = preset.title;
      _statuteRefCtrl.text = preset.statuteRef;
      _shortStatuteCtrl.text = preset.shortStatute;
      _category = preset.category;
      _practicalCtrl.text = preset.practicalMeaning;
      _trickCtrl.text = preset.employerTrick;
      _fullStatuteCtrl.text = preset.fullStatuteText;
      _safeClauseCtrl.text = preset.safeClauseSuggestion;
      _videoTitleCtrl.text = preset.videoTitle;
      _videoDurationCtrl.text = preset.videoDuration;
      _youtubeUrlCtrl.text = preset.youtubeUrl;
      _thumbnailUrlCtrl.text = preset.videoThumbnailUrl;
    });

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Výchozí texty byly obnoveny. Pro publikaci klikněte na Uložit změny.',
          ),
        ),
      );
    }
  }

  LawExplanation _buildDraftModel() {
    return LawExplanation(
      id: _idCtrl.text.trim(),
      title: _titleCtrl.text.trim(),
      statuteRef: _statuteRefCtrl.text.trim(),
      shortStatute: _shortStatuteCtrl.text.trim(),
      category: _category,
      practicalMeaning: _practicalCtrl.text.trim(),
      employerTrick: _trickCtrl.text.trim(),
      fullStatuteText: _fullStatuteCtrl.text.trim(),
      videoTitle: _videoTitleCtrl.text.trim(),
      videoDuration: _videoDurationCtrl.text.trim(),
      videoThumbnailUrl: _thumbnailUrlCtrl.text.trim(),
      youtubeUrl: _youtubeUrlCtrl.text.trim(),
      safeClauseSuggestion: _safeClauseCtrl.text.trim(),
      isPublished: _isPublished,
      sortOrder: int.tryParse(_sortOrderCtrl.text.trim()) ?? 0,
      version: widget.initialExplanation?.version ?? 1,
      updatedAt: DateTime.now(),
    );
  }

  void _openPreview() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => ExplanationPreviewSheet(explanation: _buildDraftModel()),
    );
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _saving = true);
    try {
      final model = _buildDraftModel();
      await ref.read(lawExplanationRepositoryProvider).saveExplanation(
            model,
            isNew: !_isEditing,
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              model.isPublished
                  ? 'Uloženo a verze synchronizace navýšena – změna je připravena k automatickému stažení do uživatelských aplikací.'
                  : 'Koncept vysvětlivky byl uložen.',
            ),
          ),
        );
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Chyba ukládání: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    final existing = widget.initialExplanation;
    if (existing == null) return;

    final confirmed = await showAppConfirmDialog(
      context,
      title: 'Smazat vysvětlivku?',
      message:
          'Opravdu chcete trvale smazat „${existing.title}“? Pokud byla publikovaná, navýší se synchronizační verze pro klienty.',
      confirmLabel: 'Smazat',
      isDestructive: true,
    );
    if (!confirmed) return;

    await ref.read(lawExplanationRepositoryProvider).deleteExplanation(existing);
    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final categories = {
      ...LawExplanation.defaultCategories,
      _category,
    }.toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Upravit paragraf' : 'Nový paragraf'),
        actions: [
          TextButton.icon(
            onPressed: _openPreview,
            icon: const Icon(Icons.visibility_outlined, size: 18),
            label: const Text('Náhled'),
          ),
          if (_defaultPreset != null)
            IconButton(
              tooltip: 'Obnovit výchozí text',
              onPressed: _restoreDefaultText,
              icon: const Icon(Icons.restore_rounded),
            ),
          if (_isEditing)
            IconButton(
              tooltip: 'Smazat',
              onPressed: _delete,
              icon: Icon(Icons.delete_outline_rounded, color: palette.danger),
            ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Publikováno pro uživatele'),
                    subtitle: Text(
                      _isPublished
                          ? 'Viditelné v aplikaci; uložení navýší verzi offline cache.'
                          : 'Uloženo pouze jako koncept pro administrátory.',
                    ),
                    value: _isPublished,
                    onChanged: (v) => setState(() => _isPublished = v),
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _titleCtrl,
                    onChanged: _onTitleChanged,
                    decoration: const InputDecoration(
                      labelText: 'Název ustanovení *',
                      hintText: 'např. Místo výkonu práce',
                    ),
                    validator: (v) =>
                        AppValidators.requiredText(v, label: 'Název'),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 2,
                        child: TextFormField(
                          controller: _idCtrl,
                          readOnly: _isEditing,
                          onChanged: (_) => _idManuallyEdited = true,
                          decoration: InputDecoration(
                            labelText: 'ID dokumentu *',
                            hintText: 'např. dovolena_dpp',
                            suffixIcon: _isEditing
                                ? const Icon(Icons.lock_outline_rounded, size: 18)
                                : null,
                            helperText: _isEditing
                                ? 'Pevný odkaz z uživatelské aplikace (nelze měnit).'
                                : 'Automaticky navrženo z názvu.',
                          ),
                          validator: AppValidators.slugId,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextFormField(
                          controller: _sortOrderCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Pořadí',
                          ),
                          validator: (v) => AppValidators.nonNegativeNumber(
                            v,
                            label: 'Pořadí',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: _category,
                    decoration: const InputDecoration(labelText: 'Kategorie *'),
                    items: [
                      for (final c in categories)
                        DropdownMenuItem(value: c, child: Text(c)),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _category = v);
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _statuteRefCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Úplná citace zákona (statuteRef) *',
                      hintText: 'např. § 34 odst. 1 písm. b) Zákoníku práce',
                    ),
                    validator: (v) =>
                        AppValidators.requiredText(v, label: 'Citace zákona'),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _shortStatuteCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Krátký štítek (shortStatute) *',
                      hintText: 'např. § 34 odst. 1 písm. b)',
                    ),
                    validator: (v) =>
                        AppValidators.requiredText(v, label: 'Krátký štítek'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Právní výklad a doporučení',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _practicalCtrl,
                    maxLines: 4,
                    decoration: const InputDecoration(
                      labelText: 'Co to v praxi znamená (practicalMeaning) *',
                    ),
                    validator: (v) =>
                        AppValidators.requiredText(v, label: 'Praktický význam'),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _trickCtrl,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Častý trik zaměstnavatelů (employerTrick)',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _fullStatuteCtrl,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Plné znění paragrafu (fullStatuteText)',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _safeClauseCtrl,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText:
                          'Doporučená bezpečná formulace (safeClauseSuggestion)',
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Video výklad (YouTube)',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Vložte odkaz na YouTube video a klikněte na načtení – automaticky se doplní název, délka i náhled a uloží se na server.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _youtubeUrlCtrl,
                    keyboardType: TextInputType.url,
                    onChanged: (val) {
                      if (AppValidators.extractYoutubeVideoId(val) != null &&
                          _videoTitleCtrl.text.trim().isEmpty &&
                          _videoDurationCtrl.text.trim().isEmpty) {
                        _fetchYoutubeMetadata(silentIfInvalid: true);
                      }
                    },
                    decoration: InputDecoration(
                      labelText: 'YouTube odkaz (youtubeUrl)',
                      hintText: 'https://www.youtube.com/watch?v=...',
                      suffixIcon: _loadingYoutubeMeta
                          ? const Padding(
                              padding: EdgeInsets.all(12),
                              child: SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              ),
                            )
                          : IconButton(
                              tooltip:
                                  'Načíst název, délku a náhled z YouTube',
                              onPressed: () => _fetchYoutubeMetadata(),
                              icon: const Icon(Icons.auto_fix_high_rounded),
                            ),
                    ),
                    validator: AppValidators.optionalYoutubeUrl,
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed:
                          _loadingYoutubeMeta ? null : _fetchYoutubeMetadata,
                      icon: const Icon(Icons.auto_fix_high_rounded, size: 18),
                      label: Text(
                        _loadingYoutubeMeta
                            ? 'Načítám údaje z YouTube…'
                            : 'Načíst název, délku a náhled z YouTube',
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _videoTitleCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Název videa (videoTitle)',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _videoDurationCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Délka videa (videoDuration)',
                      hintText: 'např. 3:24 min',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _thumbnailUrlCtrl,
                    keyboardType: TextInputType.url,
                    decoration: const InputDecoration(
                      labelText: 'URL náhledového obrázku (videoThumbnailUrl)',
                    ),
                    validator: AppValidators.optionalHttpUrl,
                  ),
                ],
              ),
            ),
            if (_defaultPreset != null) ...[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _restoreDefaultText,
                icon: const Icon(Icons.restore_rounded),
                label: const Text('Obnovit výchozí text'),
              ),
            ],
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _openPreview,
                    icon: const Icon(Icons.visibility_outlined),
                    label: const Text('Náhled karty'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: FilledButton.icon(
                    onPressed: _saving ? null : _save,
                    icon: const Icon(Icons.save_rounded),
                    label: Text(_saving ? 'Ukládám…' : 'Uložit změny'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}
