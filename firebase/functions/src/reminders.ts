import { FieldValue } from "firebase-admin/firestore";
import { getMessaging } from "firebase-admin/messaging";
import { onSchedule } from "firebase-functions/scheduler";
import { logger } from "firebase-functions";
import { db, REGION } from "./context";
import { reminderTargets, todayInMexico, userReminderDays } from "./warranty";

/**
 * Diario 10:00 (CDMX): busca garantías que vencen en alguno de los hitos
 * posibles (90, 60, 30, 15, 7 o 1 días) y avisa solo si el usuario tiene
 * ese hito activo en `notificationPrefs.days` (por defecto 90/30/7).
 * Crea la notificación en la app y envía push (FCM). Idempotente por
 * producto+hito mediante el arreglo `reminded`.
 * Escala: la consulta usa un índice de grupo de colecciones sobre
 * `expiresOn` y se procesa por páginas.
 */
export const warrantyReminders = onSchedule(
  { region: REGION, schedule: "0 10 * * *", timeZone: "America/Mexico_City", timeoutSeconds: 540 },
  async () => {
    const targets = reminderTargets(todayInMexico());
    let sent = 0;
    const prefsCache = new Map<string, number[]>();
    const daysFor = async (uid: string) => {
      if (!prefsCache.has(uid)) {
        prefsCache.set(uid, userReminderDays((await db.doc(`users/${uid}`).get()).get("notificationPrefs")));
      }
      return prefsCache.get(uid)!;
    };
    let cursor: FirebaseFirestore.QueryDocumentSnapshot | undefined;
    for (;;) {
      let q = db.collectionGroup("products").where("expiresOn", "in", [...targets.keys()]).orderBy("expiresOn").limit(300);
      if (cursor) q = q.startAfter(cursor);
      const page = await q.get();
      if (page.empty) break;
      for (const doc of page.docs) {
        const p = doc.data();
        const days = targets.get(p.expiresOn)!;
        if ((p.reminded ?? []).includes(days)) continue;
        const uid = doc.ref.parent.parent!.id;
        if (!(await daysFor(uid)).includes(days)) continue;
        const title = `Tu garantía vence en ${days} días`;
        const body = `${p.name} (${p.brand}). Revisa si necesitas hacerla efectiva.`;
        await db.doc(`users/${uid}/notifications/${doc.id}-${days}`).set({
          title, body, productId: doc.id, read: false, createdAt: FieldValue.serverTimestamp(),
        });
        await doc.ref.update({ reminded: FieldValue.arrayUnion(days) });
        const devices = await db.collection(`users/${uid}/devices`).get();
        const tokens = devices.docs.map((d) => d.id);
        if (tokens.length) {
          const r = await getMessaging().sendEachForMulticast({ tokens, notification: { title, body }, data: { productId: doc.id } });
          // Limpia tokens inválidos.
          await Promise.all(r.responses.map((x, i) =>
            x.error?.code === "messaging/registration-token-not-registered" ? devices.docs[i].ref.delete() : null));
        }
        sent++;
      }
      cursor = page.docs[page.docs.length - 1];
    }
    logger.info("warranty_reminders", { sent });
  },
);
