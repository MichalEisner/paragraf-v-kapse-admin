import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:paragraf_v_kapse_admin/main.dart';
import 'package:paragraf_v_kapse_admin/screens/tax/tax_parameters_screen.dart';
import 'package:paragraf_v_kapse_admin/state/auth_providers.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets(
    'Admin flow: Login screen, Demo mode, all 5 tabs, preview and simulator',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            firebaseConfiguredProvider.overrideWithValue(false),
          ],
          child: const ParagrafAdminApp(useGoogleFonts: false),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Přihlášení administrátora'), findsOneWidget);
      expect(find.text('Přihlásit se e-mailem'), findsOneWidget);
      expect(find.text('Přihlásit se přes Google'), findsOneWidget);

      // Vstup do ukázkového režimu
      final demoButton = find.text('Otevřít ukázkový režim (offline)');
      await tester.ensureVisible(demoButton);
      await tester.pumpAndSettle();
      await tester.tap(demoButton);
      await tester.pumpAndSettle();

      // 1. Přehled (Dashboard)
      expect(find.text('Synchronizační manifest (offline cache)'), findsOneWidget);
      expect(find.text('Hlášení'), findsOneWidget);
      expect(find.text('Paragrafy'), findsOneWidget);
      expect(find.text('Sazby'), findsOneWidget);
      expect(find.text('Notifikace'), findsOneWidget);

      // 2. Hlášení (Tikety bez e-mailu uživatele)
      await tester.tap(find.text('Hlášení'));
      await tester.pumpAndSettle();
      expect(find.text('Anonymní uživatel'), findsWidgets);

      // 3. Paragrafy + Náhled karty
      await tester.tap(find.text('Paragrafy'));
      await tester.pumpAndSettle();
      expect(find.text('Místo výkonu práce'), findsOneWidget);
      await tester.tap(find.text('Náhled').first);
      await tester.pumpAndSettle();
      expect(find.text('Náhled v klientské aplikaci'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pumpAndSettle();

      // 4. Daňové sazby + Simulátor
      await tester.tap(find.text('Sazby'));
      await tester.pumpAndSettle();
      final taxScrollable = find
          .descendant(
            of: find.byType(TaxParametersScreen),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(
        find.text('Kontrolní simulátor výpočtu'),
        300,
        scrollable: taxScrollable,
      );
      expect(find.text('Kontrolní simulátor výpočtu'), findsOneWidget);

      // 5. Hromadné notifikace + Live náhled
      await tester.tap(find.text('Notifikace'));
      await tester.pumpAndSettle();
      expect(find.text('Live náhled na zamykací obrazovce'), findsOneWidget);

      // 6. Samostatná obrazovka Nastavení + změna přezdívky + přepínač vzhledu
      await tester.tap(find.byTooltip('Nastavení'));
      await tester.pumpAndSettle();
      expect(find.text('Vzhled aplikace'), findsOneWidget);
      expect(find.text('Oznámení'), findsOneWidget);

      await tester.tap(find.text('Přezdívka v chatu'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).last, 'Michal – Podpora');
      await tester.tap(find.text('Uložit'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Přezdívka změněna na „Michal – Podpora“'),
        findsOneWidget,
      );

      await tester.scrollUntilVisible(
        find.text('Zabezpečení'),
        250,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.text('Zabezpečení'), findsOneWidget);
    },
  );
}
