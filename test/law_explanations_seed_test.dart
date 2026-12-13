import 'package:flutter_test/flutter_test.dart';
import 'package:paragraf_v_kapse_admin/core/utils/validators.dart';
import 'package:paragraf_v_kapse_admin/data/default_law_explanations.dart';
import 'package:paragraf_v_kapse_admin/models/law_explanation.dart';
import 'package:paragraf_v_kapse_admin/repositories/law_explanation_repository.dart';

void main() {
  group('Default law explanations seed data', () {
    test('contains exact 6 client IDs, sortOrders 0..5, and valid categories', () {
      expect(kDefaultLawExplanations, hasLength(6));
      expect(
        kDefaultLawExplanations.map((e) => e.id).toList(),
        [
          'misto_vykonu',
          'druh_prace',
          'den_nastupu',
          'zkusebni_doba',
          'konkurencni_dolozka',
          'limity_dpp_dpc',
        ],
      );

      for (var i = 0; i < kDefaultLawExplanations.length; i++) {
        final item = kDefaultLawExplanations[i];
        expect(item.sortOrder, i);
        expect(item.isPublished, isTrue);
        expect(item.version, 1);
        expect(LawExplanation.defaultCategories, contains(item.category));
        expect(AppValidators.optionalYoutubeUrl(item.youtubeUrl), isNull);

        // Ověření kompletního mapování všech polí modelu LawExplanation
        final map = item.toMap(useTimestamp: true);
        final decoded = LawExplanation.fromMap(map, docId: item.id);
        expect(decoded.id, item.id);
        expect(decoded.title, item.title);
        expect(decoded.statuteRef, item.statuteRef);
        expect(decoded.shortStatute, item.shortStatute);
        expect(decoded.category, item.category);
        expect(decoded.practicalMeaning, item.practicalMeaning);
        expect(decoded.employerTrick, item.employerTrick);
        expect(decoded.fullStatuteText, item.fullStatuteText);
        expect(decoded.videoTitle, item.videoTitle);
        expect(decoded.videoDuration, item.videoDuration);
        expect(decoded.videoThumbnailUrl, item.videoThumbnailUrl);
        expect(decoded.youtubeUrl, item.youtubeUrl);
        expect(decoded.safeClauseSuggestion, item.safeClauseSuggestion);
        expect(decoded.isPublished, isTrue);
        expect(decoded.sortOrder, i);
      }
    });

    test('findDefaultLawExplanationById returns matching preset or null', () {
      expect(findDefaultLawExplanationById('misto_vykonu')?.title,
          'Místo výkonu práce');
      expect(findDefaultLawExplanationById('neexistujici_id'), isNull);
    });
  });

  group('Seed idempotency & sync manifest', () {
    test('seeds all 6 into empty repo and does not overwrite existing items',
        () async {
      final manifestBumps = <int>[];
      final repo = DemoLawExplanationRepository(
        initial: const [],
        onManifestBump: manifestBumps.add,
      );

      // 1) První import do prázdné kolekce -> nahraje všech 6 a zvýší manifest
      final addedFirst =
          await repo.seedDefaultExplanations(kDefaultLawExplanations);
      expect(addedFirst, 6);
      expect(manifestBumps, hasLength(1));

      // Úprava jedné existující položky
      final listAfterFirst = await repo.watchAll().first;
      final edited = listAfterFirst
          .firstWhere((e) => e.id == 'misto_vykonu')
          .copyWith(title: 'Upravené místo výkonu');
      await repo.saveExplanation(edited);
      expect(manifestBumps, hasLength(2));

      // 2) Druhý import -> 0 nových, upravený text nesmí být přepsán, manifest se nezvýší
      final addedSecond =
          await repo.seedDefaultExplanations(kDefaultLawExplanations);
      expect(addedSecond, 0);
      expect(manifestBumps, hasLength(2));

      final listAfterSecond = await repo.watchAll().first;
      expect(
        listAfterSecond.firstWhere((e) => e.id == 'misto_vykonu').title,
        'Upravené místo výkonu',
      );
    });

    test('seeds only missing items when subset already exists', () async {
      final manifestBumps = <int>[];
      final repo = DemoLawExplanationRepository(
        initial: kDefaultLawExplanations.take(2).toList(),
        onManifestBump: manifestBumps.add,
      );

      final added = await repo.seedDefaultExplanations(kDefaultLawExplanations);
      expect(added, 4);
      expect(manifestBumps, hasLength(1));

      final all = await repo.watchAll().first;
      expect(all, hasLength(6));
    });

    test('togglePublished increments version and bumps manifest', () async {
      final manifestBumps = <int>[];
      final repo = DemoLawExplanationRepository(
        initial: [kDefaultLawExplanations.first],
        onManifestBump: manifestBumps.add,
      );

      await repo.togglePublished(kDefaultLawExplanations.first, false);
      final updated = (await repo.watchAll().first).first;

      expect(updated.isPublished, isFalse);
      expect(updated.version, 2);
      expect(manifestBumps, hasLength(1));
    });
  });

  group('Slug generation', () {
    test('generates clean ASCII Firestore slugs from Czech titles', () {
      expect(AppValidators.generateSlug('Dovolená u DPP'), 'dovolena_u_dpp');
      expect(
        AppValidators.generateSlug('Místo výkonu práce'),
        'misto_vykonu_prace',
      );
      expect(
        AppValidators.generateSlug('  Zkušební doba (3 měsíce)!  '),
        'zkusebni_doba_3_mesice',
      );
      expect(
        AppValidators.generateSlug('Příliš žluťoučký kůň úpěl'),
        'prilis_zlutoucky_kun_upel',
      );
    });
  });
}
