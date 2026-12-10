# Seguridad y privacidad

## Controles implementados

| Requisito | Implementación | Verificación |
|---|---|---|
| Cifrado | TLS en tránsito; Firestore y Storage cifran en reposo (AES-256, Google Cloud). | Plataforma |
| Autenticación segura | Firebase Auth (correo con verificación, Google, Apple); restablecimiento de contraseña; reautenticación reciente exigida para borrar la cuenta. | `deleteAccount` |
| Control de acceso por usuario | Todo vive en `users/{uid}/…`; las reglas solo permiten al dueño. Plan, contadores y fechas calculadas los escribe solo el servidor. | `firebase/functions/test/rules/rules.test.ts` (7 pruebas) |
| Protección de documentos | Storage `users/{uid}/receipts/*`, solo el dueño; tipos permitidos imagen/PDF; máx. 10 MB; sin sobrescritura. La IA verifica que la ruta pertenezca a quien llama. | Pruebas de reglas + `scanReceipt` |
| Protección de claves API | Clave de IA, Stripe y webhook en Secret Manager. En la app solo hay claves públicas (Firebase web, SDK de RevenueCat). | `.env.example`, `defineSecret` |
| Webhooks | RevenueCat con cabecera secreta; Stripe con firma verificada; ambos idempotentes. | `billing.ts` |
| Abuso y costos | Cuotas diarias por usuario (escaneos 50, asistente 100, reclamaciones 30). App Check recomendado. | `consumeQuota` |
| IA sin inventar condiciones | Prompt restrictivo, saneamiento en servidor, reglas que impiden "verificada" sin duración, interfaz que pide confirmación. | `logic.test.ts`, `warranty_logic_test.dart` |
| Copias de seguridad | PITR y respaldos diarios de Firestore; versionado de Storage. | `docs/DEPLOYMENT.md` §6 |
| Eliminación de cuenta y datos | Botón en Configuración → función que borra Storage, Firestore (recursivo) y Auth. | `deleteAccount`, prueba de UI |
| Panel admin | Custom claim `admin`, verificado en cada función `admin*` y en las reglas. | Pruebas de reglas |

Pendientes recomendados: activar `enforceAppCheck`, bloqueo biométrico con `local_auth`, pruebas de penetración antes del lanzamiento, y escaneo de dependencias en CI (`npm audit`, `flutter pub outdated`).

## Cumplimiento en México

La protección de datos personales en posesión de particulares se rige por la **Ley Federal de Protección de Datos Personales en Posesión de los Particulares (LFPDPPP)**. En 2025 se publicó una nueva ley que sustituyó a la de 2010 y transfirió las funciones del INAI a la Secretaría Anticorrupción y Buen Gobierno. **Valida con un abogado el texto vigente, la autoridad competente y sus lineamientos antes de publicar.**

Obligaciones atendidas por el diseño:
- **Aviso de privacidad** disponible antes de registrarse (casilla obligatoria) y en Configuración.
- **Consentimiento** expreso para datos patrimoniales (compras, precios) al aceptar el aviso.
- **Derechos ARCO** (acceso, rectificación, cancelación, oposición): edición en la app, eliminación de cuenta en la app y correo de contacto.
- **Minimización**: no se piden datos que no se usan; las cuotas y métricas de admin son agregadas.
- **Transferencias**: el proveedor de IA recibe la imagen del comprobante solo para extraer datos. Revisa y declara en el aviso las condiciones de retención del proveedor.
- **Seguridad**: medidas técnicas listadas arriba; documenta un plan de respuesta a incidentes y de notificación de vulneraciones.

## Borrador de aviso de privacidad (requiere revisión legal)

> **Aviso de Privacidad Integral — GARANTIX**
>
> **Responsable.** [Razón social], con domicilio en [domicilio], es responsable del tratamiento de tus datos personales.
>
> **Datos que tratamos.** Identificación y contacto (nombre, correo electrónico); datos patrimoniales relacionados con tus compras (productos, precios, establecimientos, fechas, comprobantes y pólizas que decidas cargar); datos técnicos (identificador del dispositivo para notificaciones). No tratamos datos personales sensibles.
>
> **Finalidades primarias.** Crear y administrar tu cuenta; almacenar tus comprobantes y garantías; calcular vencimientos y enviarte recordatorios; extraer información de tus comprobantes mediante herramientas automatizadas cuando lo solicites; generar solicitudes de reclamación; gestionar tu suscripción y brindarte soporte.
>
> **Finalidades secundarias.** Estadísticas agregadas para mejorar el servicio. Puedes oponerte escribiendo a soporte@garantix.app.
>
> **Transferencias y encargados.** Proveedores de infraestructura en la nube (Google Cloud/Firebase), de procesamiento automatizado de documentos (Anthropic), de gestión de suscripciones (RevenueCat, Apple, Google, Stripe). No vendemos tus datos.
>
> **Derechos ARCO y revocación.** Puedes ejercerlos desde la app (editar o eliminar tu cuenta) o escribiendo a soporte@garantix.app, con identificación y descripción de tu solicitud. Responderemos en los plazos que establece la ley.
>
> **Cambios.** Notificaremos cualquier cambio a este aviso en la app y en garantix.app/privacidad.
>
> Última actualización: [fecha].

## Información al consumidor (LFPC)

Los textos legales de la app (`app/lib/domain/consumer_rights.dart`) citan la Ley Federal de Protección al Consumidor: art. 77 (garantía no inferior a 90 días), art. 92 (reparación, reposición o devolución) y art. 92 Ter (bonificación no menor al 20 %). Se muestran como información general, no asesoría legal, con enlace al texto oficial: https://www.diputados.gob.mx/LeyesBiblio/pdf/LFPC.pdf. Revísalos ante cada reforma.
