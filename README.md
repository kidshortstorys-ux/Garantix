# GARANTIX — Protege lo que compras

Cartera digital inteligente de compras y garantías: escanea tickets y facturas, guarda los comprobantes de forma privada, cuenta los días que le quedan a cada garantía, avisa 90/30/7 días antes del vencimiento y genera reclamaciones con base en la Ley Federal de Protección al Consumidor (LFPC).

## Contenido del repositorio

| Carpeta | Qué es | Estado |
|---|---|---|
| `app/` | App móvil **Flutter** (iOS, Android y Web) con las 16 pantallas | Compila, `flutter analyze` sin observaciones, 18 pruebas pasan |
| `firebase/functions/` | Backend **Cloud Functions** (TypeScript): IA, suscripciones, recordatorios, admin, borrado de cuenta | Compila, 10 pruebas unitarias pasan |
| `firebase/*.rules` | Reglas de seguridad de Firestore y Storage | 7 pruebas en el emulador pasan |
| `admin/` | Panel administrativo web, solo para la función `admin` | Listo para Firebase Hosting |
| `prototype/` | Prototipo HTML interactivo (16 pantallas + panel admin con datos de ejemplo) | Se abre en cualquier navegador |
| `docs/` | Arquitectura, despliegue, seguridad y privacidad | — |

## Inicio rápido (modo demo, sin credenciales)

```bash
cd app
flutter pub get
flutter run -d chrome          # o un emulador iOS/Android
```

Sin `USE_FIREBASE=true` la app corre en **modo demo local**: datos de ejemplo en memoria y un aviso visible en la interfaz. En ese modo **no se simulan** la IA, la nube ni los pagos: esas acciones explican qué configuración les falta. El asistente responde con una base de conocimiento local (LFPC + tus productos), con la etiqueta de que no es IA.

## Modo producción

1. Crea el proyecto en Firebase y configúralo (ver [docs/DEPLOYMENT.md](docs/DEPLOYMENT.md)).
2. Despliega reglas, índices y funciones: `cd firebase && firebase deploy`.
3. Ejecuta la app con tus claves públicas:

```bash
flutter run --dart-define=USE_FIREBASE=true --dart-define=REVENUECAT_IOS_KEY=appl_xxx --dart-define=REVENUECAT_ANDROID_KEY=goog_xxx
```

Todas las variables están en [`.env.example`](.env.example). Los secretos (clave de IA, Stripe, webhook de RevenueCat) viven **solo** en Secret Manager de Cloud Functions y nunca llegan al dispositivo.

## Pruebas

```bash
# App (lógica de garantías, asistente local, carta de reclamación, flujo completo de UI)
cd app && flutter analyze && flutter test

# Backend (vencimientos, recordatorios, RevenueCat, saneamiento de la IA)
cd firebase/functions && npm install && npm test

# Reglas de seguridad (requiere firebase-tools y Java 11+)
cd firebase && firebase emulators:exec --only firestore,storage --project demo-garantix \
  "cd functions && npx tsc -p tsconfig.test.json && node --test lib-test/test/rules/*.test.js"
```

## Qué está implementado

**MVP (funcional):** registro e inicio de sesión (correo, Google, Apple), tutorial, panel principal con valor total y contadores, alta manual y edición de productos, escáner (foto, carga privada a Storage y extracción con IA en Premium), contador de días, estados (activa / por vencer / vencida / por confirmar), recordatorios locales 90/30/7 días y push desde el servidor, notificaciones, buscador sin acentos, categorías, historial, reclamaciones con carta generada y seguimiento de estado, derechos del consumidor, planes con límite de 5 productos en Free, perfil, modo claro/oscuro/sistema, eliminación de cuenta y datos.

**Backend:** extracción de comprobantes con Claude y salida estructurada, asistente y redactor de reclamaciones, webhooks de RevenueCat y Stripe con idempotencia, cálculo de vencimientos en el servidor, recordatorios diarios por FCM, métricas y gestión de incidencias para administradores, cortesías de Premium, cuotas diarias por usuario.

**La IA no inventa garantías:** el prompt lo prohíbe, el servidor descarta cualquier plazo sin texto literal del comprobante (`sanitizeReceipt`), las reglas de Firestore impiden marcar como verificada una garantía sin duración y la interfaz pide confirmación al usuario. Las tres capas tienen pruebas.

## Pendiente antes de publicar (requiere tus cuentas o decisiones)

- Crear el proyecto de Firebase y ejecutar `flutterfire configure` (genera `google-services.json` / `GoogleService-Info.plist`).
- Dar de alta los productos `garantix_premium_monthly` y `garantix_premium_annual` en App Store Connect y Google Play Console, y el entitlement `premium` en RevenueCat.
- Clave de API de Anthropic, cuenta de Stripe (solo web) y dominio `garantix.app` (aviso de privacidad y términos).
- Revisión legal del aviso de privacidad y de los textos sobre la LFPC (borradores en `docs/SECURITY_PRIVACY.md`).
- Bloqueo biométrico: el interruptor existe; falta integrar `local_auth`.
- Pruebas de carga antes de anunciar capacidad para cientos de miles de usuarios (plan en `docs/ARCHITECTURE.md`).
- Íconos y capturas de tienda.
