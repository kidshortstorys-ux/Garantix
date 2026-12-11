import 'dart:async';

import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'app/app_state.dart';
import 'app/config.dart';
import 'app/router.dart';
import 'app/theme.dart';
import 'data/demo_backend.dart';
import 'data/firebase_backend.dart';
import 'services/billing_service.dart';
import 'services/reminder_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('es');
  final prefs = await SharedPreferences.getInstance();
  final state = AppConfig.useFirebase ? await _firebaseState() : demoState();
  state
    ..onboardingDone = prefs.getBool('onboardingDone') ?? false
    ..remindersEnabled = prefs.getBool('reminders') ?? true
    ..reminderDays = parseReminderDays(prefs.getStringList('reminderDays'))
    ..consentVersion = prefs.getString('consentVersion')
    ..themeMode = ThemeMode.values[prefs.getInt('themeMode') ?? 0];
  state.addListener(() {
    prefs.setBool('onboardingDone', state.onboardingDone);
    prefs.setBool('reminders', state.remindersEnabled);
    prefs.setStringList('reminderDays', [
      for (final d in state.reminderDays) '$d',
    ]);
    final c = state.consentVersion;
    if (c != null) prefs.setString('consentVersion', c);
    prefs.setInt('themeMode', state.themeMode.index);
  });
  runApp(GarantixApp(state: state));
}

/// Estado sin backend: datos de ejemplo en memoria, claramente señalado.
AppState demoState({DemoStore? store}) {
  final s = store ?? DemoStore();
  return AppState(
    auth: DemoAuth(s),
    data: DemoData(s),
    ai: DemoAi(s),
    billing: DemoBilling(s),
    isDemo: true,
  );
}

Future<AppState> _firebaseState() async {
  await Firebase.initializeApp(
    options: kIsWeb
        ? const FirebaseOptions(
            apiKey: AppConfig.webApiKey,
            appId: AppConfig.webAppId,
            messagingSenderId: AppConfig.webSenderId,
            projectId: AppConfig.webProjectId,
            storageBucket: AppConfig.webStorageBucket,
            authDomain: AppConfig.webAuthDomain,
          )
        : null,
  );
  await _initAppCheck();
  _initCrashlytics();
  final functions = functionsInstance();
  final placeholder = DemoBilling(DemoStore(seed: false));
  final reminders = ReminderService();
  // Registra el token FCM del dispositivo para los recordatorios push.
  FirebaseAuth.instance.authStateChanges().listen((u) async {
    if (u == null || kIsWeb) return;
    final settings = await FirebaseMessaging.instance.requestPermission();
    if (settings.authorizationStatus == AuthorizationStatus.denied) return;
    final messaging = FirebaseMessaging.instance;
    messaging.onRegistered.listen(
      (token) =>
          FirebaseFirestore.instance.doc('users/${u.uid}/devices/$token').set({
            'token': token,
            'platform': defaultTargetPlatform.name,
            'updatedAt': FieldValue.serverTimestamp(),
          }),
    );
    await messaging.register();
  });
  return AppState(
    auth: FirebaseAuthGateway(functions),
    data: FirestoreDataGateway(functions),
    ai: FunctionsAiGateway(functions),
    billing: placeholder,
    reminders: reminders,
    billingFactory: RevenueCatBilling.init,
  );
}

/// App Check real (Play Integrity / App Attest / reCAPTCHA v3). No se activa
/// si no está configurado: nunca se simula.
Future<void> _initAppCheck() async {
  if (!AppConfig.enableAppCheck) return;
  if (kIsWeb && AppConfig.recaptchaSiteKey.isEmpty) return;
  await FirebaseAppCheck.instance.activate(
    providerAndroid: kDebugMode
        ? const AndroidDebugProvider()
        : const AndroidPlayIntegrityProvider(),
    providerApple: kDebugMode
        ? const AppleDebugProvider()
        : const AppleAppAttestWithDeviceCheckFallbackProvider(),
    providerWeb: kIsWeb
        ? ReCaptchaV3Provider(AppConfig.recaptchaSiteKey)
        : null,
  );
}

/// Crashlytics solo en iOS/Android y solo si se habilitó explícitamente.
void _initCrashlytics() {
  if (!AppConfig.enableCrashlytics || kIsWeb || kDebugMode) return;
  final c = FirebaseCrashlytics.instance;
  FlutterError.onError = c.recordFlutterFatalError;
  PlatformDispatcher.instance.onError = (e, st) {
    unawaited(c.recordError(e, st, fatal: true));
    return true;
  };
}

class GarantixApp extends StatefulWidget {
  const GarantixApp({super.key, required this.state});
  final AppState state;
  @override
  State<GarantixApp> createState() => _GarantixAppState();
}

class _GarantixAppState extends State<GarantixApp> {
  late final router = buildRouter(widget.state);

  @override
  Widget build(BuildContext context) => AppScope(
    state: widget.state,
    child: ListenableBuilder(
      listenable: widget.state,
      builder: (_, _) => MaterialApp.router(
        title: 'Garantix',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(Brightness.light),
        darkTheme: buildTheme(Brightness.dark),
        themeMode: widget.state.themeMode,
        locale: const Locale('es', 'MX'),
        supportedLocales: const [
          Locale('es', 'MX'),
          Locale('es'),
          Locale('en'),
        ],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        routerConfig: router,
      ),
    ),
  );
}
