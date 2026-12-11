/// Configuración por entorno vía `--dart-define` (nunca claves secretas aquí:
/// la clave de IA vive solo en Cloud Functions como secreto).
///
///   flutter run --dart-define=USE_FIREBASE=true \
///     --dart-define=REVENUECAT_IOS_KEY=appl_xxx \
///     --dart-define=REVENUECAT_ANDROID_KEY=goog_xxx
library;

class AppConfig {
  /// Si es `false`, la app corre en MODO DEMO LOCAL: datos en memoria,
  /// sin nube, sin IA y sin pagos. Se indica visualmente en la interfaz.
  static const useFirebase = bool.fromEnvironment('USE_FIREBASE');

  /// Claves PÚBLICAS de RevenueCat (SDK keys), seguras en el cliente.
  static const revenueCatIosKey = String.fromEnvironment('REVENUECAT_IOS_KEY');
  static const revenueCatAndroidKey = String.fromEnvironment(
    'REVENUECAT_ANDROID_KEY',
  );

  /// Región de Cloud Functions.
  static const functionsRegion = String.fromEnvironment(
    'FUNCTIONS_REGION',
    defaultValue: 'us-central1',
  );

  /// Opciones de Firebase para Web (en iOS/Android se leen de
  /// GoogleService-Info.plist / google-services.json).
  static const webApiKey = String.fromEnvironment('FIREBASE_WEB_API_KEY');
  static const webAppId = String.fromEnvironment('FIREBASE_WEB_APP_ID');
  static const webProjectId = String.fromEnvironment('FIREBASE_PROJECT_ID');
  static const webSenderId = String.fromEnvironment('FIREBASE_SENDER_ID');
  static const webStorageBucket = String.fromEnvironment(
    'FIREBASE_STORAGE_BUCKET',
  );
  static const webAuthDomain = String.fromEnvironment('FIREBASE_AUTH_DOMAIN');

  /// App Check (protege Cloud Functions de llamadas que no vienen de la
  /// app). Actívalo solo tras registrar la app en Firebase › App Check.
  static const enableAppCheck = bool.fromEnvironment('ENABLE_APP_CHECK');

  /// Clave PÚBLICA de reCAPTCHA v3 para App Check en la versión web.
  static const recaptchaSiteKey = String.fromEnvironment('RECAPTCHA_SITE_KEY');

  /// Reporte de fallos con Firebase Crashlytics (solo iOS/Android). No
  /// envía datos personales: solo trazas técnicas del error.
  static const enableCrashlytics = bool.fromEnvironment('ENABLE_CRASHLYTICS');

  /// Entitlement configurado en RevenueCat.
  static const premiumEntitlement = 'premium';

  static const privacyNoticeUrl = 'https://garantix.app/privacidad';
  static const termsUrl = 'https://garantix.app/terminos';
  static const supportEmail = 'soporte@garantix.app';
}
