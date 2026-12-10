/**
 * Pruebas de reglas de seguridad contra el emulador de Firebase.
 *   npm run test:rules   (requiere firebase-tools y Java 11+)
 */
import { after, before, beforeEach, test } from "node:test";
import { readFileSync } from "node:fs";
import {
  assertFails, assertSucceeds, initializeTestEnvironment, type RulesTestEnvironment,
} from "@firebase/rules-unit-testing";
import { doc, getDoc, setDoc, updateDoc, deleteDoc } from "firebase/firestore";
import { ref, uploadBytes, getBytes } from "firebase/storage";

let env: RulesTestEnvironment;

const product = (extra: Record<string, unknown> = {}) => ({
  name: "Licuadora", brand: "Oster", category: "appliances", price: 1299, currency: "MXN",
  store: "Walmart", purchaseDate: "2026-11-01T00:00:00.000",
  warranty: { months: 12, source: "receipt", terms: null, evidenceNote: null }, receiptPaths: [], ...extra,
});

before(async () => {
  env = await initializeTestEnvironment({
    projectId: "demo-garantix",
    firestore: { rules: readFileSync("../firestore.rules", "utf8"), host: "127.0.0.1", port: 8080 },
    storage: { rules: readFileSync("../storage.rules", "utf8"), host: "127.0.0.1", port: 9199 },
  });
});
after(() => env.cleanup());
beforeEach(async () => {
  await env.clearFirestore();
  await env.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    await setDoc(doc(db, "users/ana"), { productCount: 0, entitlement: { active: false, plan: "free" } });
    await setDoc(doc(db, "users/beto"), { productCount: 5, entitlement: { active: false, plan: "free" } });
    await setDoc(doc(db, "users/ana/products/p1"), product());
  });
});

test("un usuario lee sus productos pero NO los de otro", async () => {
  const ana = env.authenticatedContext("ana").firestore();
  const beto = env.authenticatedContext("beto").firestore();
  await assertSucceeds(getDoc(doc(ana, "users/ana/products/p1")));
  await assertFails(getDoc(doc(beto, "users/ana/products/p1")));
  await assertFails(getDoc(doc(env.unauthenticatedContext().firestore(), "users/ana/products/p1")));
});

test("no se puede escribir en la cuenta de otro usuario", async () => {
  const beto = env.authenticatedContext("beto").firestore();
  await assertFails(setDoc(doc(beto, "users/ana/products/x"), product()));
  await assertFails(deleteDoc(doc(beto, "users/ana/products/p1")));
});

test("el cliente no puede auto-asignarse Premium ni alterar contadores", async () => {
  const ana = env.authenticatedContext("ana").firestore();
  await assertFails(updateDoc(doc(ana, "users/ana"), { "entitlement.active": true }));
  await assertFails(updateDoc(doc(ana, "users/ana"), { productCount: -100 }));
  await assertFails(updateDoc(doc(ana, "users/ana"), { billing: { manual: { active: true } } }));
  await assertSucceeds(updateDoc(doc(ana, "users/ana"), { displayName: "Ana" }));
});

test("plan Free: máximo 5 productos", async () => {
  const beto = env.authenticatedContext("beto").firestore();
  await assertFails(setDoc(doc(beto, "users/beto/products/x"), product()));
  await env.withSecurityRulesDisabled((ctx) =>
    updateDoc(doc(ctx.firestore(), "users/beto"), { "entitlement.active": true }));
  await assertSucceeds(setDoc(doc(beto, "users/beto/products/x"), product()));
});

test("garantía sin duración no puede marcarse como verificada", async () => {
  const ana = env.authenticatedContext("ana").firestore();
  await assertFails(setDoc(doc(ana, "users/ana/products/x"), product({ warranty: { months: null, source: "receipt" } })));
  await assertSucceeds(setDoc(doc(ana, "users/ana/products/y"), product({ warranty: { months: null, source: "unknown" } })));
  await assertFails(setDoc(doc(ana, "users/ana/products/z"), product({ price: -1 })));
  await assertFails(setDoc(doc(ana, "users/ana/products/w"), product({ expiresOn: "2099-01-01" })));
  await assertFails(updateDoc(doc(ana, "users/ana/products/p1"), { reminded: [] }));
  await assertSucceeds(updateDoc(doc(ana, "users/ana/products/p1"), { price: 999 }));
});

test("notificaciones: solo marcar como leídas; incidencias y admin cerrados", async () => {
  await env.withSecurityRulesDisabled((ctx) =>
    setDoc(doc(ctx.firestore(), "users/ana/notifications/n1"), { title: "t", read: false }));
  const ana = env.authenticatedContext("ana").firestore();
  await assertSucceeds(updateDoc(doc(ana, "users/ana/notifications/n1"), { read: true }));
  await assertFails(updateDoc(doc(ana, "users/ana/notifications/n1"), { title: "x" }));
  await assertFails(getDoc(doc(ana, "admin/costs")));
  const admin = env.authenticatedContext("root", { admin: true }).firestore();
  await assertSucceeds(getDoc(doc(admin, "admin/costs")));
  await assertSucceeds(getDoc(doc(admin, "users/ana")));
});

test("Storage: comprobantes privados por usuario", async () => {
  const anaS = env.authenticatedContext("ana").storage();
  const betoS = env.authenticatedContext("beto").storage();
  const img = new Uint8Array([0xff, 0xd8, 0xff]);
  await assertSucceeds(uploadBytes(ref(anaS, "users/ana/receipts/t1.jpg"), img, { contentType: "image/jpeg" }));
  await assertFails(getBytes(ref(betoS, "users/ana/receipts/t1.jpg")));
  await assertFails(uploadBytes(ref(betoS, "users/ana/receipts/t2.jpg"), img, { contentType: "image/jpeg" }));
  await assertFails(uploadBytes(ref(anaS, "users/ana/receipts/x.exe"), img, { contentType: "application/x-msdownload" }));
});
