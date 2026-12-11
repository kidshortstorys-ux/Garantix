import { initializeApp, getApps } from "firebase-admin/app";
import { getFirestore } from "firebase-admin/firestore";
import { HttpsError, type CallableRequest } from "firebase-functions/https";

if (getApps().length === 0) initializeApp();
export const db = getFirestore();

export const REGION = process.env.FUNCTIONS_REGION ?? "us-central1";

/**
 * App Check: actívalo con ENFORCE_APP_CHECK=true en functions/.env SOLO
 * después de registrar la app en Firebase App Check (Play Integrity, App
 * Attest y reCAPTCHA para web). Rechaza llamadas que no vengan de tu app.
 */
export const ENFORCE_APP_CHECK = process.env.ENFORCE_APP_CHECK === "true";

export function requireUid(req: CallableRequest): string {
  if (!req.auth?.uid) throw new HttpsError("unauthenticated", "Inicia sesión.");
  return req.auth.uid;
}

export function requireAdmin(req: CallableRequest): string {
  const uid = requireUid(req);
  if (req.auth?.token?.admin !== true) {
    throw new HttpsError("permission-denied", "Se requieren permisos de administrador.");
  }
  return uid;
}

/** El plan se decide SOLO en servidor (webhooks); nunca se confía en el cliente. */
export async function requirePremium(uid: string): Promise<void> {
  const snap = await db.doc(`users/${uid}`).get();
  if (snap.get("entitlement.active") !== true) {
    throw new HttpsError("permission-denied", "Función disponible en GARANTIX PREMIUM.");
  }
}

/** Límite diario por usuario para controlar costos y abuso. */
export async function consumeQuota(uid: string, kind: string, limit: number): Promise<void> {
  const day = new Date().toISOString().slice(0, 10);
  const ref = db.doc(`users/${uid}/usage/${day}`);
  await db.runTransaction(async (tx) => {
    const used = ((await tx.get(ref)).get(kind) as number | undefined) ?? 0;
    if (used >= limit) {
      throw new HttpsError("resource-exhausted", "Alcanzaste el límite diario. Intenta mañana.");
    }
    tx.set(ref, { [kind]: used + 1 }, { merge: true });
  });
}
