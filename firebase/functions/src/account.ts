import { getAuth } from "firebase-admin/auth";
import { FieldValue } from "firebase-admin/firestore";
import { getStorage } from "firebase-admin/storage";
import { HttpsError, onCall } from "firebase-functions/https";
import * as functionsV1 from "firebase-functions/v1";
import { db, REGION, requireUid } from "./context";
import { leaveFamilyOnDelete } from "./family";

/** Crea el perfil al registrarse. El plan inicia en Free. */
export const onUserCreated = functionsV1.region(REGION).auth.user().onCreate(async (user) => {
  await db.doc(`users/${user.uid}`).set({
    displayName: user.displayName ?? "",
    email: user.email ?? null,
    createdAt: FieldValue.serverTimestamp(),
    lastActiveAt: FieldValue.serverTimestamp(),
    productCount: 0,
    entitlement: { active: false, plan: "free", expiresAt: null, willRenew: false, source: null },
    notificationPrefs: { reminders: true, days: [90, 30, 7] },
  }, { merge: true });
});

/**
 * Eliminación de cuenta y datos (requisito de App Store 5.1.1(v), Google
 * Play y derecho de cancelación ARCO). Borra Firestore, Storage y Auth.
 * Las suscripciones de tienda deben cancelarse en la tienda; se avisa en la app.
 */
export const deleteAccount = onCall({ region: REGION, timeoutSeconds: 300 }, async (req) => {
  const uid = requireUid(req);
  const authTime = Number(req.auth?.token?.auth_time ?? 0);
  if (Date.now() / 1000 - authTime > 60 * 60 * 24) {
    throw new HttpsError("failed-precondition", "Por seguridad, vuelve a iniciar sesión antes de eliminar tu cuenta.");
  }
  await leaveFamilyOnDelete(uid);
  await getStorage().bucket().deleteFiles({ prefix: `users/${uid}/` });
  await db.recursiveDelete(db.doc(`users/${uid}`));
  await db.collection("deletions").add({ at: FieldValue.serverTimestamp() }); // métrica anónima
  await getAuth().deleteUser(uid);
  return { ok: true };
});

/** Ticket de soporte desde el Centro de ayuda → incidencias del panel admin. */
export const reportIncident = onCall({ region: REGION }, async (req) => {
  const uid = requireUid(req);
  const subject = String(req.data?.subject ?? "").slice(0, 140).trim();
  const message = String(req.data?.message ?? "").slice(0, 4000).trim();
  if (!subject || !message) throw new HttpsError("invalid-argument", "Escribe asunto y mensaje.");
  const ref = await db.collection("incidents").add({
    uid, subject, message, status: "open", priority: "normal", createdAt: FieldValue.serverTimestamp(),
  });
  return { id: ref.id };
});
