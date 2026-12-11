# Instalación y despliegue

## 1. Requisitos

- Flutter estable (probado con 3.50 / Dart 3.14), Xcode 16+ (iOS) y Android Studio (Android).
- Node.js 22 y `npm i -g firebase-tools`; Java 11+ para los emuladores.
- Cuentas: Firebase (plan Blaze, necesario para Cloud Functions y Secret Manager), Anthropic (API), RevenueCat, Apple Developer, Google Play Console y Stripe (solo web).

## 2. Firebase

```bash
firebase login
firebase projects:create garantix-prod           # y garantix-staging para pruebas
cd firebase && cp .firebaserc.example .firebaserc
```

En la consola de Firebase:
1. **Authentication** → habilita Correo/contraseña, Google y Apple (Apple requiere Service ID y clave en Apple Developer).
2. **Firestore** en modo producción, región `nam5` o `us-central1`.
3. **Storage** con el bucket predeterminado.
4. **Cloud Messaging**: sube la clave APNs (.p8) para iOS.
5. **App Check** (recomendado): registra la app con Play Integrity (Android), App Attest (iOS) y reCAPTCHA v3 (web). Compila la app con `--dart-define=ENABLE_APP_CHECK=true` (y `RECAPTCHA_SITE_KEY=…` para web). Cuando veas en la consola que casi todo el tráfico llega verificado, agrega `ENFORCE_APP_CHECK=true` al `.env` de las funciones y vuelve a desplegar: desde entonces la IA y el plan Familiar rechazan llamadas que no vengan de tu app.
6. **Crashlytics** (opcional): actívalo en la consola y compila con `--dart-define=ENABLE_CRASHLYTICS=true`. Solo envía trazas técnicas de errores, no tickets ni datos personales. Para ver nombres de funciones en fallos nativos de Android, agrega el plugin de Gradle `com.google.firebase.crashlytics` siguiendo la guía de FlutterFire.

Conecta la app:

```bash
dart pub global activate flutterfire_cli
cd app && flutterfire configure --project garantix-prod
```

## 3. Secretos y parámetros

```bash
cd firebase
firebase functions:secrets:set ANTHROPIC_API_KEY        # clave de la API de Claude
firebase functions:secrets:set REVENUECAT_WEBHOOK_AUTH  # cadena aleatoria larga
firebase functions:secrets:set STRIPE_SECRET_KEY        # sk_live_… (solo web)
firebase functions:secrets:set STRIPE_WEBHOOK_SECRET    # whsec_…
```

Parámetros no secretos en `firebase/functions/.env.garantix-prod`:

```
AI_MODEL=claude-opus-5-5
STRIPE_PRICE_MONTHLY=price_…
STRIPE_PRICE_ANNUAL=price_…
STRIPE_PRICE_FAMILY=price_…
WEB_APP_URL=https://garantix.app
# ENFORCE_APP_CHECK=true   ← solo después de configurar App Check
```

## 4. Desplegar

```bash
cd firebase
firebase deploy --only firestore:rules,firestore:indexes,storage
firebase deploy --only functions
```

Hosting (app web y panel admin):

```bash
cd app && flutter build web --release --dart-define=USE_FIREBASE=true --dart-define=FIREBASE_WEB_API_KEY=… # (resto de FIREBASE_*)
cd ../admin && cp config.example.js config.js   # completa la config web pública
cd ../firebase && firebase target:apply hosting app garantix-app && firebase target:apply hosting admin garantix-admin
firebase deploy --only hosting
```

Otorgar el primer administrador:

```bash
cd firebase/functions
GOOGLE_APPLICATION_CREDENTIALS=/ruta/service-account.json node scripts/grant-admin.mjs <UID>
```

Para mayor protección del panel admin, colócalo detrás de Identity-Aware Proxy o restringe el dominio con App Check.

## 5. Suscripciones

**RevenueCat**
1. Crea el proyecto y las apps iOS/Android; copia las claves públicas del SDK (`appl_…`, `goog_…`) a los `--dart-define`.
2. Entitlement `premium`; productos `garantix_premium_monthly` ($49 MXN/mes), `garantix_premium_annual` ($399 MXN/año) y `garantix_family_monthly` ($79 MXN/mes, plan Familiar); Offering *default* con los tres paquetes, todos ligados al entitlement `premium`.
   - **Prueba gratis de 14 días**: se configura en cada tienda como *oferta introductoria / free trial* de 2 semanas en los tres productos. Las tiendas solo la dan la primera vez. La app la anuncia; no la simula.
   - **Plan Familiar**: el titular compra `garantix_family_monthly`; desde *Perfil → Mi familia* agrega hasta 4 correos de personas que ya tengan cuenta. Las funciones `familyAddMember` / `familyRemoveMember` les dan Premium mientras el titular pague (fuente `family` en `users/{uid}.billing`). No se comparten datos entre cuentas. No actives el *Family Sharing* propio de Apple para este producto, para no duplicar el beneficio.
3. Webhook: `https://<región>-<proyecto>.cloudfunctions.net/revenuecatWebhook`, cabecera `Authorization: Bearer <REVENUECAT_WEBHOOK_AUTH>`.

**App Store Connect / Google Play Console**: crea un grupo de suscripciones con ambos productos, precio en MXN y textos de renovación automática. RevenueCat necesita la clave In-App Purchase (App Store) y la cuenta de servicio de Google Play.

**Stripe (solo web)**: productos y precios recurrentes en MXN (mensual, anual y familiar; la prueba de 14 días la agrega `createCheckoutSession` solo la primera vez); webhook a `stripeWebhook` con los eventos `customer.subscription.created/updated/deleted`. No enlaces a Stripe desde la app móvil.

## 6. Copias de seguridad

```bash
gcloud firestore databases update --database='(default)' --enable-pitr        # recuperación a un punto en el tiempo (7 días)
gcloud firestore backups schedules create --database='(default)' --recurrence=daily --retention=14d
```

Storage: habilita *Object Versioning* o una política de retención y una exportación periódica a un bucket de otra región.

## 7. Publicación en App Store y Google Play

Lista de verificación:
- [ ] `applicationId` / Bundle ID definitivos (hoy `com.garantix.garantix`), versión en `pubspec.yaml`.
- [ ] Íconos (`flutter_launcher_icons`) y pantalla de inicio con el logotipo.
- [ ] Firma: `key.properties` + keystore para Android (no versionar); certificados y perfiles para iOS.
- [ ] iOS: `platform :ios, '15.0'` en el Podfile (requisito de Firebase), capacidades *Sign in with Apple*, *Push Notifications*, *Background Modes → Remote notifications*.
- [ ] Textos de permisos (cámara y fotos) ya incluidos en `Info.plist`.
- [ ] **Inicio con Apple** disponible porque se ofrece Google (guía 4.8 de App Store).
- [ ] **Eliminación de cuenta dentro de la app** (guía 5.1.1(v)) y URL pública de eliminación para Google Play: implementado en Configuración → Eliminar mi cuenta.
- [ ] Suscripciones solo con compras integradas, botón "Restaurar compras", condiciones de renovación visibles: implementado en Planes.
- [ ] Etiquetas de privacidad (App Store) y formulario de Seguridad de los datos (Google Play): datos de contacto, compras, fotos y documentos; cifrado en tránsito; posibilidad de eliminación.
- [ ] Aviso de privacidad y términos publicados en `garantix.app`.
- [ ] Builds: `flutter build ipa --dart-define=USE_FIREBASE=true …` y `flutter build appbundle --dart-define=USE_FIREBASE=true …`.
- [ ] TestFlight y prueba interna en Google Play antes de producción.

## 8. Operación

- Crashlytics (opcional, `ENABLE_CRASHLYTICS=true`). Analytics no está incluido; si lo agregas, pide consentimiento.
- Avisos: cada usuario elige 90/60/30/15/7/1 días (`users/{uid}.notificationPrefs.days`); la función diaria `warrantyReminders` respeta esa elección.
- Consentimiento: `users/{uid}.consent.version`. Si cambias el aviso de privacidad, sube `consentVersionCurrent` en `app/lib/app/app_state.dart` para volver a pedirlo.
- Alertas de presupuesto en Google Cloud y en la consola de Anthropic.
- Revisar diariamente `incidents` desde el panel admin.
