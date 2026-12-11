/**
 * Plan Familiar: el titular comparte Premium con hasta 4 personas más.
 * Compartir el PLAN no comparte DATOS: cada miembro conserva su cuenta
 * aislada (las reglas de Firestore/Storage no cambian) y el titular solo
 * ve el correo con el que agregó a cada persona.
 */
import { getAuth } from "firebase-admin/auth";
import { FieldValue } from "firebase-admin/firestore";
import { HttpsError, onCall } from "firebase-functions/https";
import { db, ENFORCE_APP_CHECK, REGION, requireUid } from "./context";
import { applySource, ownsFamilyPlan, syncFamily } from "./billing";
import { FAMILY_SEATS } from "./warranty";

interface Member { uid: string; email: string; addedAt: string }

function members(snap: FirebaseFirestore.DocumentSnapshot): Member[] {
  return (snap.get("family.members") ?? []) as Member[];
}

export const familyAddMember = onCall({ region: REGION, enforceAppCheck: ENFORCE_APP_CHECK }, async (req) => {
  const ownerUid = requireUid(req);
  const email = String(req.data?.email ?? "").trim().toLowerCase();
  if (!/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(email)) throw new HttpsError("invalid-argument", "Escribe un correo válido.");
  const owner = await db.doc(`users/${ownerUid}`).get();
  if (!ownsFamilyPlan(owner.get("entitlement"))) {
    throw new HttpsError("permission-denied", "Necesitas el plan GARANTIX FAMILIAR activo para agregar personas.");
  }
  const list = members(owner);
  if (list.length >= FAMILY_SEATS - 1) throw new HttpsError("resource-exhausted", `El plan Familiar admite ${FAMILY_SEATS} personas en total.`);
  let memberUid: string;
  try {
    memberUid = (await getAuth().getUserByEmail(email)).uid;
  } catch {
    throw new HttpsError("not-found", "Esa persona primero debe crear su cuenta en Garantix con ese correo.");
  }
  if (memberUid === ownerUid) throw new HttpsError("invalid-argument", "Ya eres el titular del plan.");
  if (list.some((m) => m.uid === memberUid)) throw new HttpsError("already-exists", "Esa persona ya está en tu plan.");
  const member = await db.doc(`users/${memberUid}`).get();
  const otherOwner = member.get("billing.family.familyOwner");
  if (member.get("billing.family.active") === true && otherOwner && otherOwner !== ownerUid) {
    throw new HttpsError("failed-precondition", "Esa persona ya pertenece a otro plan Familiar.");
  }
  await db.doc(`users/${ownerUid}`).set(
    { family: { members: FieldValue.arrayUnion({ uid: memberUid, email, addedAt: new Date().toISOString() }) } },
    { merge: true },
  );
  await syncFamily(ownerUid);
  return { ok: true };
});

/** El titular quita a alguien, o un miembro sale por su cuenta (uid propio). */
export const familyRemoveMember = onCall({ region: REGION, enforceAppCheck: ENFORCE_APP_CHECK }, async (req) => {
  const uid = requireUid(req);
  const target = String(req.data?.uid ?? uid);
  const ownerUid = target === uid
    ? ((await db.doc(`users/${uid}`).get()).get("billing.family.familyOwner") as string | undefined) ?? uid
    : uid;
  const ownerRef = db.doc(`users/${ownerUid}`);
  const list = members(await ownerRef.get());
  const entry = list.find((m) => m.uid === target);
  if (!entry) throw new HttpsError("not-found", "Esa persona no está en el plan.");
  await ownerRef.update({ "family.members": FieldValue.arrayRemove(entry) });
  await applySource(target, "family", { active: false, plan: "free", expiresAt: null, willRenew: false });
  return { ok: true };
});

/** Al eliminar una cuenta: retira a sus miembros o la saca de su familia. */
export async function leaveFamilyOnDelete(uid: string) {
  const snap = await db.doc(`users/${uid}`).get();
  for (const m of members(snap)) {
    await applySource(m.uid, "family", { active: false, plan: "free", expiresAt: null, willRenew: false });
  }
  const ownerUid = snap.get("billing.family.familyOwner") as string | undefined;
  if (ownerUid) {
    const ownerRef = db.doc(`users/${ownerUid}`);
    const entry = members(await ownerRef.get()).find((m) => m.uid === uid);
    if (entry) await ownerRef.update({ "family.members": FieldValue.arrayRemove(entry) });
  }
}
