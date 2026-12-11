/**
 * Suscripciones. Fuente de verdad: servidor.
 *  - Móvil (App Store / Google Play) vía RevenueCat → webhook `revenuecatWebhook`.
 *  - Web vía Stripe Checkout → `createCheckoutSession` + `stripeWebhook`.
 * Cada fuente se guarda en users/{uid}.billing.{source}; el campo
 * agregado `entitlement` (que leen la app y las reglas) se recalcula.
 */
import { FieldValue } from "firebase-admin/firestore";
import { defineSecret, defineString } from "firebase-functions/params";
import { HttpsError, onCall, onRequest } from "firebase-functions/https";
import { logger } from "firebase-functions";
import Stripe from "stripe";
import { db, REGION, requireUid } from "./context";
import { FAMILY_SEATS, planFromProduct, type Plan } from "./warranty";

const RC_WEBHOOK_AUTH = defineSecret("REVENUECAT_WEBHOOK_AUTH");
const STRIPE_SECRET_KEY = defineSecret("STRIPE_SECRET_KEY");
const STRIPE_WEBHOOK_SECRET = defineSecret("STRIPE_WEBHOOK_SECRET");
const STRIPE_PRICE_MONTHLY = defineString("STRIPE_PRICE_MONTHLY", { default: "" });
const STRIPE_PRICE_ANNUAL = defineString("STRIPE_PRICE_ANNUAL", { default: "" });
const STRIPE_PRICE_FAMILY = defineString("STRIPE_PRICE_FAMILY", { default: "" });
const WEB_APP_URL = defineString("WEB_APP_URL", { default: "https://garantix.app" });

export interface SourceState {
  active: boolean;
  plan: Plan;
  expiresAt: string | null;
  willRenew: boolean;
  billingIssue?: boolean;
  updatedAt?: string;
  /** Solo en la fuente "family": uid del titular que comparte su plan. */
  familyOwner?: string;
}

/**
 * Combina fuentes: activo si alguna lo está. Prioriza lo que el usuario
 * paga él mismo (Familiar > Anual > Mensual) sobre ser miembro de una familia.
 */
export function aggregate(billing: Record<string, SourceState | undefined>): SourceState & { source: string | null } {
  const active = Object.entries(billing).filter(([, s]) => s?.active) as [string, SourceState][];
  if (active.length === 0) return { active: false, plan: "free", expiresAt: null, willRenew: false, source: null };
  const rank = ([src, s]: [string, SourceState]) =>
    src === "family" ? 0 : s.plan === "family" ? 3 : s.plan === "premiumAnnual" ? 2 : 1;
  active.sort((a, b) => rank(b) - rank(a));
  const [source, s] = active[0];
  return { ...s, source };
}

/** ¿El usuario paga él mismo un plan Familiar activo? (no basta con ser miembro) */
export function ownsFamilyPlan(ent: { active?: boolean; plan?: string; source?: string | null } | undefined): boolean {
  return ent?.active === true && ent.plan === "family" && ent.source !== "family";
}

export async function applySource(uid: string, source: string, state: SourceState) {
  const ref = db.doc(`users/${uid}`);
  await db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    const billing = { ...(snap.get("billing") ?? {}), [source]: { ...state, updatedAt: new Date().toISOString() } };
    tx.set(ref, { billing, entitlement: aggregate(billing) }, { merge: true });
  });
  if (source !== "family") await syncFamily(uid);
}

/**
 * Propaga el plan Familiar del titular a sus miembros: activo mientras el
 * titular pague; se retira en cuanto deja de pagar. Los miembros NO ven los
 * datos del titular ni entre sí: cada cuenta sigue aislada por las reglas.
 */
export async function syncFamily(ownerUid: string) {
  const owner = await db.doc(`users/${ownerUid}`).get();
  const members = ((owner.get("family.members") ?? []) as { uid: string }[]).slice(0, FAMILY_SEATS - 1);
  if (members.length === 0) return;
  const ent = owner.get("entitlement");
  const active = ownsFamilyPlan(ent);
  for (const m of members) {
    await applySource(m.uid, "family", {
      active,
      plan: active ? "family" : "free",
      expiresAt: active ? ent?.expiresAt ?? null : null,
      willRenew: active ? ent?.willRenew ?? false : false,
      familyOwner: ownerUid,
    });
  }
}

/** Traduce un evento de RevenueCat al estado de la fuente (función pura, probada). */
export function revenueCatState(ev: {
  type: string; product_id?: string; expiration_at_ms?: number | null;
}, prev?: SourceState): SourceState | null {
  const plan: Plan = planFromProduct(ev.product_id);
  const expiresAt = ev.expiration_at_ms ? new Date(ev.expiration_at_ms).toISOString() : prev?.expiresAt ?? null;
  switch (ev.type) {
    case "INITIAL_PURCHASE":
    case "RENEWAL":
    case "PRODUCT_CHANGE":
    case "UNCANCELLATION":
    case "NON_RENEWING_PURCHASE":
      return { active: true, plan, expiresAt, willRenew: ev.type !== "NON_RENEWING_PURCHASE" };
    case "CANCELLATION": // sigue activo hasta que expire el periodo pagado
      return { active: prev?.active ?? true, plan: prev?.plan ?? plan, expiresAt, willRenew: false };
    case "BILLING_ISSUE":
      return { ...(prev ?? { active: true, plan, expiresAt, willRenew: true }), billingIssue: true };
    case "EXPIRATION":
      return { active: false, plan: "free", expiresAt, willRenew: false };
    default:
      return null; // TEST, TRANSFER, SUBSCRIBER_ALIAS, etc.
  }
}

export const revenuecatWebhook = onRequest(
  { region: REGION, secrets: [RC_WEBHOOK_AUTH] },
  async (req, res) => {
    if (req.method !== "POST" || req.get("authorization") !== `Bearer ${RC_WEBHOOK_AUTH.value()}`) {
      res.status(401).send("unauthorized");
      return;
    }
    const ev = req.body?.event;
    if (!ev?.id || !ev?.app_user_id) {
      res.status(400).send("bad event");
      return;
    }
    // Idempotencia: cada evento se procesa una sola vez.
    const logRef = db.doc(`subscriptionEvents/rc_${ev.id}`);
    try {
      await logRef.create({
        source: "revenuecat", type: ev.type, uid: ev.app_user_id, productId: ev.product_id ?? null,
        at: FieldValue.serverTimestamp(),
      });
    } catch {
      res.status(200).send("duplicate");
      return;
    }
    const uid = String(ev.app_user_id);
    if (!(await db.doc(`users/${uid}`).get()).exists) {
      logger.warn("rc_unknown_user", { uid });
      res.status(200).send("ignored");
      return;
    }
    const prev = (await db.doc(`users/${uid}`).get()).get("billing.revenuecat") as SourceState | undefined;
    const next = revenueCatState(ev, prev);
    if (next) await applySource(uid, "revenuecat", next);
    res.status(200).send("ok");
  },
);

function stripe() {
  return new Stripe(STRIPE_SECRET_KEY.value());
}

/** Solo web: crea una sesión de Stripe Checkout. Nunca se usa dentro de la app móvil. */
export const createCheckoutSession = onCall(
  { region: REGION, secrets: [STRIPE_SECRET_KEY] },
  async (req) => {
    const uid = requireUid(req);
    const plan: Plan = req.data?.plan === "premiumAnnual" || req.data?.plan === "family" ? req.data.plan : "premiumMonthly";
    const price = { premiumMonthly: STRIPE_PRICE_MONTHLY, premiumAnnual: STRIPE_PRICE_ANNUAL, family: STRIPE_PRICE_FAMILY }[
      plan as Exclude<Plan, "free">
    ].value();
    if (!price) throw new HttpsError("failed-precondition", "Precio de Stripe no configurado.");
    // Prueba gratuita de 14 días solo la primera vez que el usuario se suscribe.
    const hadSubscription = (await db.doc(`users/${uid}`).get()).get("billing.stripe") != null;
    const session = await stripe().checkout.sessions.create({
      mode: "subscription",
      line_items: [{ price, quantity: 1 }],
      client_reference_id: uid,
      customer_email: req.auth?.token?.email,
      subscription_data: { metadata: { uid, plan }, ...(hadSubscription ? {} : { trial_period_days: 14 }) },
      success_url: `${WEB_APP_URL.value()}/suscripcion?ok=1`,
      cancel_url: `${WEB_APP_URL.value()}/planes`,
      locale: "es",
    });
    return { url: session.url };
  },
);

export const stripeWebhook = onRequest(
  { region: REGION, secrets: [STRIPE_SECRET_KEY, STRIPE_WEBHOOK_SECRET] },
  async (req, res) => {
    let event: Stripe.Event;
    try {
      event = stripe().webhooks.constructEvent(req.rawBody, req.get("stripe-signature") ?? "", STRIPE_WEBHOOK_SECRET.value());
    } catch {
      res.status(400).send("invalid signature");
      return;
    }
    try {
      await db.doc(`subscriptionEvents/st_${event.id}`).create({ source: "stripe", type: event.type, at: FieldValue.serverTimestamp() });
    } catch {
      res.status(200).send("duplicate");
      return;
    }
    if (event.type.startsWith("customer.subscription.")) {
      const sub = event.data.object as Stripe.Subscription;
      const uid = sub.metadata?.uid;
      if (uid) {
        const active = ["active", "trialing", "past_due"].includes(sub.status);
        const periodEnd = sub.items.data[0]?.current_period_end;
        await applySource(uid, "stripe", {
          active,
          plan: active ? planFromProduct(sub.metadata?.plan === "family" ? "family" : sub.metadata?.plan === "premiumAnnual" ? "annual" : "") : "free",
          expiresAt: periodEnd ? new Date(periodEnd * 1000).toISOString() : null,
          willRenew: !sub.cancel_at_period_end,
          billingIssue: sub.status === "past_due",
        });
      }
    }
    res.status(200).send("ok");
  },
);
