import { FieldValue } from "firebase-admin/firestore";
import { onDocumentWritten } from "firebase-functions/firestore";
import { db, REGION } from "./context";
import { expiresOn } from "./warranty";

/**
 * Mantiene campos calculados por el servidor:
 *  - products.expiresOn (YYYY-MM-DD) para la consulta de recordatorios.
 *  - users.productCount para el límite del plan Free en las reglas.
 */
export const onProductWrite = onDocumentWritten(
  { region: REGION, document: "users/{uid}/products/{pid}" },
  async (event) => {
    const { uid } = event.params;
    const before = event.data?.before;
    const after = event.data?.after;
    const userRef = db.doc(`users/${uid}`);
    if (!before?.exists && after?.exists) await userRef.set({ productCount: FieldValue.increment(1) }, { merge: true });
    if (before?.exists && !after?.exists) await userRef.set({ productCount: FieldValue.increment(-1) }, { merge: true });
    if (!after?.exists) return;
    const p = after.data()!;
    const exp = expiresOn(String(p.purchaseDate ?? ""), p.warranty?.months ?? null);
    if (p.expiresOn !== exp) await after.ref.update({ expiresOn: exp, reminded: [] });
  },
);
