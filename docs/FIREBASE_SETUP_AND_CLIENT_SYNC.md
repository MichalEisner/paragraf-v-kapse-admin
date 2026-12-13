# Nastavení Firebase a napojení klientské aplikace „Paragraf v kapse“

Tento průvodce shrnuje kroky potřebné pro zprovoznění nově vytvářeného Firebase projektu a propojení administrační i uživatelské aplikace.

---

## 1. Nastavení ve Firebase Console

### 1.1 Vytvoření projektu a aplikace
1. V [Firebase Console](https://console.firebase.google.com/) vytvořte nový projekt (např. `paragraf-v-kapse`).
2. V kořenu tohoto repozitáře spusťte FlutterFire CLI:
   ```bash
   dart pub global activate flutterfire_cli
   flutterfire configure --project=<VAS_PROJECT_ID>
   ```
   Příkaz vygeneruje reálný soubor `lib/firebase_options.dart` a přidá `google-services.json` (Android) a `GoogleServiceInfo.plist` (iOS).

### 1.2 Firebase Authentication (Admin + anonymní klient)
1. V sekci **Authentication → Sign-in method** zapněte:
   - **Email/Password** (pro správce),
   - **Google** (pro přihlášení administrátorů přes Google – pro Android nezapomeňte doplnit SHA-1 otisk do Project Settings),
   - **Anonymous** (pro klientskou aplikaci, aby mohla bez přihlašovací obrazovky zakládat tikety a bezpečně k nim číst odpovědi).
2. Vytvořte první administrátorský účet v **Authentication → Users**.
3. Udělte účtu oprávnění administrátora alespoň jedním z těchto způsobů:
   - **Doporučený pro rychlý start:** ve Firestore vytvořte kolekci `admins`, dokument s ID `<UID_ADMINISTRATORA>` a polem `active: true` (a volitelně `email`).
   - **Custom Claim (produkční):** přes Firebase Admin SDK nastavte uživateli claim:
     ```ts
     await getAuth().setCustomUserClaims(uid, { admin: true });
     ```

### 1.3 Cloud Firestore a bezpečnostní pravidla
1. V sekci **Firestore Database** vytvořte databázi v regionu **`europe-west3`** nebo **`europe-west1`** (Production mode).
2. Nasaďte pravidla a indexy ze složky `firebase/`:
   ```bash
   cd firebase
   firebase login
   firebase use <VAS_PROJECT_ID>
   firebase deploy --only firestore:rules,firestore:indexes
   ```

### 1.4 Cloud Functions & FCM (Firebase Cloud Messaging)
1. Pro nasazení Cloud Functions přepněte projekt na plán **Blaze** (Pay-as-you-go – volný limit bohatě pokryje provoz).
2. Nainstalujte závislosti a nasaďte funkce:
   ```bash
   cd firebase/functions
   npm install
   npm run build
   cd ..
   firebase deploy --only functions
   ```
3. Funkce běží v regionu **`europe-west1`** (`sendCampaignNotification`, `notifyTicketReply`).

---

## 2. Napojení uživatelské aplikace „Paragraf v kapse“ (offline-first)

Klientská aplikace používá stejný Firebase projekt a udržuje 100% offline cache lokálně (např. Hive / SharedPreferences / SQLite).

### 2.1 Kontrola verze při spuštění (`app_config/sync_manifest`)
Při spuštění aplikace s připojením k internetu klient přečte **jediný dokument** `app_config/sync_manifest`:

```dart
Future<void> syncContentIfNeeded(FirebaseFirestore db, LocalCache cache) async {
  try {
    final manifestSnap = await db
        .collection('app_config')
        .doc('sync_manifest')
        .get()
        .timeout(const Duration(seconds: 4));

    if (!manifestSnap.exists) return;
    final data = manifestSnap.data()!;
    final remoteLawVer = (data['lawExplanationsVersion'] as num?)?.toInt() ?? 0;
    final remoteTaxVer = (data['taxParametersVersion'] as num?)?.toInt() ?? 0;

    // 1) Stažení právních vysvětlivek pouze při zvýšení verze
    if (remoteLawVer > cache.lawExplanationsVersion) {
      final expSnap = await db
          .collection('law_explanations')
          .where('isPublished', isEqualTo: true)
          .orderBy('sortOrder')
          .get();
      final items = expSnap.docs
          .map((d) => LawExplanation.fromMap(d.data(), docId: d.id))
          .toList();
      await cache.saveLawExplanations(items, version: remoteLawVer);
    }

    // 2) Stažení daňových sazeb pouze při zvýšení verze
    if (remoteTaxVer > cache.taxParametersVersion) {
      final taxSnap = await db
          .collection('app_config')
          .doc('tax_parameters')
          .get();
      if (taxSnap.exists && taxSnap.data() != null) {
        final params = TaxParameters.fromMap(taxSnap.data()!);
        await cache.saveTaxParameters(params, version: remoteTaxVer);
      }
    }
  } catch (_) {
    // Offline nebo timeout: aplikace plynule pokračuje z lokální cache.
  }
}
```

### 2.2 Přihlášení k FCM tématům v klientské aplikaci
Po povolení push notifikací přihlaste klientskou aplikaci k odběru témat, která odpovídají admin rozhraní:
```dart
final fcm = FirebaseMessaging.instance;
await fcm.subscribeToTopic('all_users');
await fcm.subscribeToTopic('law_updates');
await fcm.subscribeToTopic('calculator_updates');
```

### 2.3 Odeslání hlášení od uživatele bez přihlašovací obrazovky (`feedback_tickets`)
1. Při startu klienta nebo před odesláním tiketu zavolejte tiché anonymní přihlášení:
   ```dart
   if (FirebaseAuth.instance.currentUser == null) {
     await FirebaseAuth.instance.signInAnonymously();
   }
   final uid = FirebaseAuth.instance.currentUser!.uid;
   ```
2. Do dokumentu `feedback_tickets/{ticketId}` uložte:
   - `userId: uid` (nutné pro `firestore.rules`, aby uživatel viděl odpovědi jen ke svému tiketu),
   - `status: 'submitted'`,
   - `userEmail`: volitelné (může být `null`, pokud uživatel nechce kontakt uvést),
   - `fcmToken`: aktuální `await FirebaseMessaging.instance.getToken()`, pokud chce uživatel dostat push při odpovědi admina,
   - úvodní zprávu zapište do subkolekce `feedback_tickets/{ticketId}/messages` se `sender: 'user'`.
