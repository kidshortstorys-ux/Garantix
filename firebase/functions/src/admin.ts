/**
 * Panel administrativo. Todas las funciones exigen el custom claim
 * `admin: true` (ver scripts/grant-admin.mjs). Los ingresos mostrados son
 * ESTIMACIONES a partir de suscriptores activos y precios de lista; las
 * cifras contables reales vienen de RevenueCat / Stripe (netas de comisiones
 * de tienda e impuestos).
 */
import { FieldValue, Timestamp } from "firebase-admin/firestore";
import { HttpsError, onCall } from "firebase-functions/https";
import { onSchedule } from "firebase-functions/scheduler";
import { db, REGION, requireAdmin } from "./context";
import { applySource } from "./billing";
import { conversionRate, estimatedMrr, todayInMexico } from "./warranty";

async function count(q: FirebaseFirestore.Query): Promise<number> {
  return (await q.count().get()).data().count;
}

export async function liveMetrics() {
  const users = db.collection("users");
  const since30 = Timestamp.fromMillis(Date.now() - 30 * 864e5);
  const [total, active30, premium, monthly, annual, familyAll, familyMembers, products, cancels30, openIncidents, deletions30] = await Promise.all([
    count(users),
    count(users.where("lastActiveAt", ">=", since30)),
    count(users.where("entitlement.active", "==", true)),
    count(users.where("entitlement.active", "==", true).where("entitlement.plan", "==", "premiumMonthly")),
    count(users.where("entitlement.active", "==", true).where("entitlement.plan", "==", "premiumAnnual")),
    count(users.where("entitlement.active", "==", true).where("entitlement.plan", "==", "family")),
    // Miembros invitados (no pagan): su fuente es "family".
    count(users.where("entitlement.active", "==", true).where("entitlement.source", "==", "family")),
    count(db.collectionGroup("products")),
    count(db.collection("subscriptionEvents").where("type", "in", ["CANCELLATION", "customer.subscription.deleted"]).where("at", ">=", since30)),
    count(db.collection("incidents").where("status", "in", ["open", "in_progress"])),
    count(db.collection("deletions").where("at", ">=", since30)),
  ]);
  const family = familyAll - familyMembers; // titulares que pagan
  const mrr = estimatedMrr(monthly, annual, family);
  return {
    totalUsers: total, activeUsers30d: active30, premium, premiumMonthly: monthly, premiumAnnual: annual, familyOwners: family, familyMembers,
    products, cancellations30d: cancels30, openIncidents, accountDeletions30d: deletions30,
    conversionRatePct: conversionRate(premium, total),
    estimatedMrrMxn: mrr, estimatedArrMxn: mrr * 12,
  };
}

/** Instantánea diaria para las gráficas de crecimiento (barata de leer). */
export const dailyStats = onSchedule(
  { region: REGION, schedule: "55 23 * * *", timeZone: "America/Mexico_City" },
  async () => {
    const m = await liveMetrics();
    await db.doc(`admin/stats/daily/${todayInMexico()}`).set({ ...m, at: FieldValue.serverTimestamp() });
  },
);

export const adminMetrics = onCall({ region: REGION }, async (req) => {
  requireAdmin(req);
  const [live, hist, costs, incidents] = await Promise.all([
    liveMetrics(),
    db.collection("admin/stats/daily").orderBy("at", "desc").limit(90).get(),
    db.doc("admin/costs").get(),
    db.collection("incidents").orderBy("createdAt", "desc").limit(50).get(),
  ]);
  return {
    live,
    history: hist.docs.map((d) => ({ date: d.id, ...d.data(), at: undefined })).reverse(),
    costs: costs.data() ?? {},
    incidents: incidents.docs.map((d) => {
      const x = d.data();
      return { id: d.id, subject: x.subject, status: x.status, priority: x.priority,
        createdAt: (x.createdAt as Timestamp | undefined)?.toDate().toISOString() ?? null };
    }),
  };
});

/** Costos operativos capturados por finanzas (MXN/mes). */
export const adminUpdateCosts = onCall({ region: REGION }, async (req) => {
  const adminUid = requireAdmin(req);
  const allowed = ["infraestructura", "ia", "tiendasComisiones", "soporte", "marketing", "otros"];
  const costs: Record<string, number> = {};
  for (const k of allowed) {
    const v = Number(req.data?.[k] ?? 0);
    if (!Number.isFinite(v) || v < 0) throw new HttpsError("invalid-argument", `Valor inválido: ${k}`);
    costs[k] = v;
  }
  await db.doc("admin/costs").set({ ...costs, updatedBy: adminUid, updatedAt: FieldValue.serverTimestamp() });
  return { ok: true };
});

export const adminUpdateIncident = onCall({ region: REGION }, async (req) => {
  const adminUid = requireAdmin(req);
  const status = String(req.data?.status);
  if (!["open", "in_progress", "resolved"].includes(status)) throw new HttpsError("invalid-argument", "Estado inválido.");
  await db.doc(`incidents/${String(req.data?.id)}`).update({
    status, updatedBy: adminUid, updatedAt: FieldValue.serverTimestamp(),
  });
  return { ok: true };
});

/** Cortesías/promociones: otorga o revoca Premium manual con caducidad. */
export const adminGrantPlan = onCall({ region: REGION }, async (req) => {
  const adminUid = requireAdmin(req);
  const uid = String(req.data?.uid ?? "");
  const days = Number(req.data?.days ?? 0);
  if (!(await db.doc(`users/${uid}`).get()).exists) throw new HttpsError("not-found", "Usuario no encontrado.");
  const active = days > 0;
  await applySource(uid, "manual", {
    active, plan: active ? "premiumMonthly" : "free",
    expiresAt: active ? new Date(Date.now() + days * 864e5).toISOString() : null, willRenew: false,
  });
  await db.collection("subscriptionEvents").add({ source: "manual", type: active ? "GRANT" : "REVOKE", uid, by: adminUid, at: FieldValue.serverTimestamp() });
  return { ok: true };
});

/** Expira cortesías manuales vencidas. */
export const expireManualGrants = onSchedule(
  { region: REGION, schedule: "15 0 * * *", timeZone: "America/Mexico_City" },
  async () => {
    const now = new Date().toISOString();
    const q = await db.collection("users").where("billing.manual.active", "==", true).where("billing.manual.expiresAt", "<", now).get();
    for (const d of q.docs) await applySource(d.id, "manual", { active: false, plan: "free", expiresAt: null, willRenew: false });
  },
);
