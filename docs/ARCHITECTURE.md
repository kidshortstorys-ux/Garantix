# Arquitectura de GARANTIX

## Vista general

```
 App Flutter (iOS/Android/Web)          Panel admin (web)
   │  Firebase Auth (correo, Google, Apple)     │ custom claim admin
   │  Firestore  (users/{uid}/**)               │
   │  Storage    (users/{uid}/receipts/*)       │
   │  Callable Functions ───────────────────────┤
   │  RevenueCat SDK (StoreKit / Play Billing)  │
   ▼                                            ▼
 Cloud Functions (Node 22, TypeScript)
   ├─ scanReceipt / assistant / draftClaim  ──►  API de Claude (clave en Secret Manager)
   ├─ revenuecatWebhook  ◄── RevenueCat
   ├─ createCheckoutSession / stripeWebhook ◄──► Stripe (solo web)
   ├─ onProductWrite (expiresOn, productCount)
   ├─ warrantyReminders (diario 10:00 CDMX) ──► FCM
   ├─ onUserCreated / deleteAccount / reportIncident
   └─ adminMetrics / adminUpdateCosts / adminUpdateIncident / adminGrantPlan / dailyStats
```

### Capas de la app (`app/lib`)

| Capa | Archivos | Responsabilidad |
|---|---|---|
| Dominio | `domain/models.dart`, `warranty_logic.dart`, `consumer_rights.dart` | Modelos y reglas puras: vencimientos, estados, recordatorios, límites del plan, búsqueda, contenido legal. Sin dependencias de Firebase; 100 % probado. |
| Datos | `data/backend.dart` (contratos), `firebase_backend.dart`, `demo_backend.dart` | Las pantallas solo conocen las interfaces `AuthGateway`, `DataGateway`, `AiGateway`, `BillingGateway`. |
| Servicios | `services/billing_service.dart`, `reminder_service.dart` | RevenueCat y notificaciones locales. |
| Estado | `app/app_state.dart` | `ChangeNotifier` + `InheritedNotifier`, sin paquetes extra. |
| UI | `ui/screens/*`, `ui/widgets/common.dart`, `app/theme.dart`, `app/router.dart` | 16 pantallas, `go_router` con `StatefulShellRoute` para la barra inferior. |

## Esquema de base de datos (Firestore)

```
users/{uid}
  displayName, email, createdAt, lastActiveAt
  productCount: int                     ← servidor (onProductWrite)
  entitlement: {active, plan, expiresAt, willRenew, source}   ← servidor
  billing: {revenuecat?, stripe?, manual?: {active, plan, expiresAt, willRenew, billingIssue}}
  notificationPrefs: {reminders: bool}

users/{uid}/products/{productId}
  name, brand, model?, serialNumber?, category, price, currency, store,
  purchaseDate (ISO), receiptPaths[], notes?, createdAt, updatedAt
  warranty: {months: int|null, source: receipt|manufacturerPolicy|userConfirmed|legalMinimum|unknown,
             terms?, evidenceNote?}
  expiresOn: "YYYY-MM-DD"|null          ← servidor
  reminded: [90, 60, 30, 15, 7, 1]      ← servidor (idempotencia; avisa solo en los días que eligió el usuario)
  returnPolicy: {days, source, evidenceNote} ← plazo de devolución (impreso o confirmado)

users/{uid}/claims/{claimId}       productId, description, remedy, status, createdAt, history[]
users/{uid}/notifications/{id}     title, body, productId?, read, createdAt   (servidor crea)
users/{uid}/devices/{fcmToken}     token, platform, updatedAt
users/{uid}/usage/{YYYY-MM-DD}     scans, assistant, claims       (cuotas, solo servidor)

subscriptionEvents/{id}   source, type, uid, productId, at        (idempotencia + auditoría)
incidents/{id}            uid, subject, message, status, priority, createdAt
admin/costs               costos operativos mensuales (MXN)
admin/stats/daily/{date}  instantánea diaria de métricas
deletions/{id}            métrica anónima de cuentas eliminadas
```

Storage: `users/{uid}/receipts/{archivo}` (imagen o PDF, máx. 10 MB).

## Flujos clave

**Escaneo:** foto → `uploadReceipt` (Storage privado) → si es Premium, `scanReceipt` valida que la ruta pertenezca al usuario, aplica cuota diaria, envía la imagen a Claude con salida estructurada (Zod) y esfuerzo bajo, sanea el resultado (descarta garantías sin evidencia literal) → la app muestra cada campo con su nivel de confianza → el usuario confirma en el formulario.

**Garantía sin información verificable:** queda `source: unknown, months: null`, estado "Por confirmar", sin recordatorios, con un aviso que pide confirmarla con la póliza. Solo cuando el usuario captura la duración pasa a `userConfirmed`.

**Suscripción móvil:** `Purchases.purchase()` (RevenueCat, con el uid de Firebase como `appUserID`) → la tienda cobra → RevenueCat llama a `revenuecatWebhook` → `users/{uid}.entitlement` se actualiza → la app y las reglas lo leen. La cancelación mantiene Premium hasta `expiresAt`; `EXPIRATION` lo desactiva. Restaurar compras y administrar la suscripción usan la tienda (cumple App Store 3.1.1 y la política de Google Play Billing).

**Suscripción web:** `createCheckoutSession` → Stripe Checkout → `stripeWebhook` (firma verificada) → misma estructura `billing.stripe`. Stripe nunca se muestra dentro de la app móvil.

**Recordatorios:** `onProductWrite` calcula `expiresOn`; `warrantyReminders` consulta diariamente el grupo `products` donde `expiresOn ∈ {hoy+90, hoy+30, hoy+7}` (índice de grupo de colecciones), crea la notificación y envía push. Además la app programa recordatorios locales que funcionan sin conexión.

## Escalabilidad (hacia cientos de miles de usuarios)

Diseño que escala horizontalmente sin cambios de código:
- Datos particionados por usuario (`users/{uid}/…`), sin documentos globales calientes en la ruta de escritura del usuario.
- Funciones sin estado (Cloud Functions 2.ª generación sobre Cloud Run, autoescalado). Ajustar `maxInstances` y `concurrency` según pruebas.
- Recordatorios con consulta indexada y paginada (300 por página); cada día solo toca las garantías que vencen en tres fechas concretas.
- Métricas de admin con agregaciones `count()` y una instantánea diaria (no se leen colecciones completas).
- Cuotas diarias de IA por usuario para controlar costos y abuso; caché del prompt del asistente.

**No se asume capacidad sin medirla.** Antes del lanzamiento:
1. Prueba de carga en un proyecto de *staging* con k6 o Artillery contra las funciones callable (objetivos sugeridos: p95 < 800 ms sin IA, tasa de error < 0,1 %).
2. Simular 500 000 productos con vencimientos distribuidos y medir la duración de `warrantyReminders` (límite de 540 s; si se acerca, dividir por fecha o usar Cloud Tasks).
3. Revisar límites de la cuenta de la API de IA (tasa por minuto) y de FCM.
4. Activar alertas de presupuesto y monitoreo (Cloud Monitoring, Crashlytics).

## Preparado para la expansión futura

| Expansión | Punto de extensión ya presente |
|---|---|
| Planes familiares | `entitlement` se calcula por fuentes (`billing.*`); añadir `families/{id}` con miembros y una fuente `family`. Las reglas pueden aceptar `isFamilyMember`. |
| Integración con comercios | `WarrantySource` admite nuevos orígenes; endpoint HTTPS autenticado por comercio que escribe en `users/{uid}/products` con consentimiento. |
| Garantías digitales emitidas por comercios | `warranty.source = merchantIssued` + firma del comercio en `warranty.evidence`. |
| Fabricantes y alertas de retiro | Colección `recalls/{id}` por marca/modelo; función que cruza con `products` por `brand+model` y crea notificaciones. |
| Servicios de reparación | `claims` ya tiene historial de estados; agregar `providers/{id}` y asignación. |
| Transferencia de garantías | Función callable que mueve el producto y sus comprobantes entre usuarios con aceptación del receptor. |
| B2B | Las funciones de admin y el modelo por fuentes permiten cuentas de organización (`orgs/{id}`) con roles por custom claims. |
| Expansión internacional | Moneda por producto (`currency`), contenido legal aislado en `consumer_rights.dart`, región de funciones configurable, textos listos para internacionalizar. |
