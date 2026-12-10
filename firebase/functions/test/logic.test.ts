import { test } from "node:test";
import assert from "node:assert/strict";
import {
  addMonths, expiresOn, reminderTargets, todayInMexico, estimatedMrr, conversionRate, PRICES_MXN,
} from "../src/warranty";
import { revenueCatState, aggregate, type SourceState } from "../src/billing";
import { sanitizeReceipt, type Receipt } from "../src/ai";

test("addMonths respeta fin de mes y años bisiestos", () => {
  assert.equal(addMonths("2026-01-31", 1), "2026-02-28");
  assert.equal(addMonths("2028-01-31T00:00:00.000", 1), "2028-02-29");
  assert.equal(addMonths("2026-11-15", 3), "2027-02-15");
});

test("expiresOn no inventa vencimiento sin duración válida", () => {
  assert.equal(expiresOn("2026-01-10", null), null);
  assert.equal(expiresOn("2026-01-10", 0), null);
  assert.equal(expiresOn("2026-01-10", 1.5), null);
  assert.equal(expiresOn("2026-01-10", 12), "2027-01-10");
});

test("reminderTargets = hoy + 90/30/7", () => {
  const t = reminderTargets("2026-12-10");
  assert.deepEqual([...t.entries()], [["2027-03-10", 90], ["2027-01-09", 30], ["2026-12-17", 7]]);
});

test("todayInMexico usa la zona de CDMX", () => {
  // 2026-12-11 03:00 UTC = 2026-12-10 21:00 en CDMX
  assert.equal(todayInMexico(new Date("2026-12-11T03:00:00Z")), "2026-12-10");
});

test("precios y métricas de negocio", () => {
  assert.equal(PRICES_MXN.premiumMonthly * 12 - PRICES_MXN.premiumAnnual, 289);
  assert.equal(estimatedMrr(10, 12), 990 + 899);
  assert.equal(conversionRate(5, 200), 2.5);
  assert.equal(conversionRate(0, 0), 0);
});

test("RevenueCat: compra, cancelación (sigue activo) y expiración", () => {
  const buy = revenueCatState({ type: "INITIAL_PURCHASE", product_id: "garantix_premium_annual", expiration_at_ms: Date.UTC(2027, 0, 1) })!;
  assert.equal(buy.active, true);
  assert.equal(buy.plan, "premiumAnnual");
  const cancel = revenueCatState({ type: "CANCELLATION", product_id: "garantix_premium_annual" }, buy)!;
  assert.equal(cancel.active, true);
  assert.equal(cancel.willRenew, false);
  const exp = revenueCatState({ type: "EXPIRATION", product_id: "garantix_premium_annual" }, cancel)!;
  assert.equal(exp.active, false);
  assert.equal(revenueCatState({ type: "TEST" }), null);
});

test("aggregate combina fuentes y prioriza anual", () => {
  const m: SourceState = { active: true, plan: "premiumMonthly", expiresAt: null, willRenew: true };
  const a: SourceState = { active: true, plan: "premiumAnnual", expiresAt: null, willRenew: true };
  assert.equal(aggregate({ stripe: m, revenuecat: a }).plan, "premiumAnnual");
  assert.equal(aggregate({ stripe: { ...m, active: false } }).active, false);
  assert.equal(aggregate({}).plan, "free");
});

const base: Receipt = {
  productName: { value: "Pantalla 55", confidence: 0.95 },
  brand: { value: "Hisense", confidence: 0.9 },
  model: { value: null, confidence: 0 },
  price: { value: 8999, confidence: 0.97 },
  store: { value: "Coppel", confidence: 0.99 },
  purchaseDate: { value: "2026-11-28", confidence: 0.9 },
  category: "electronics",
  warranty: { printedOnReceipt: true, months: 12, evidenceText: "GARANTIA 12 MESES" },
};

test("sanitizeReceipt conserva garantía con evidencia literal", () => {
  assert.equal(sanitizeReceipt(base).warranty.months, 12);
});

test("sanitizeReceipt descarta garantía sin evidencia (la IA no inventa)", () => {
  const r = sanitizeReceipt({ ...base, warranty: { printedOnReceipt: true, months: 24, evidenceText: null } });
  assert.deepEqual(r.warranty, { printedOnReceipt: false, months: null, evidenceText: null });
  const r2 = sanitizeReceipt({ ...base, warranty: { printedOnReceipt: false, months: 12, evidenceText: "x" } });
  assert.equal(r2.warranty.months, null);
});

test("sanitizeReceipt normaliza fecha, precio y confianza", () => {
  const r = sanitizeReceipt({ ...base, purchaseDate: { value: "28/11/2026", confidence: 3 }, price: { value: -5, confidence: 0.5 } });
  assert.equal(r.purchaseDate.value, null);
  assert.equal(r.purchaseDate.confidence, 1);
  assert.equal(r.price.value, null);
});
