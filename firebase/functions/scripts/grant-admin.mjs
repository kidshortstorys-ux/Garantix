// Otorga o revoca el rol de administrador (custom claim).
// Uso: GOOGLE_APPLICATION_CREDENTIALS=sa.json node scripts/grant-admin.mjs <uid> [--revoke]
import { initializeApp, applicationDefault } from "firebase-admin/app";
import { getAuth } from "firebase-admin/auth";

const [uid, flag] = process.argv.slice(2);
if (!uid) { console.error("Uso: node scripts/grant-admin.mjs <uid> [--revoke]"); process.exit(1); }
initializeApp({ credential: applicationDefault() });
await getAuth().setCustomUserClaims(uid, flag === "--revoke" ? {} : { admin: true });
console.log(`${flag === "--revoke" ? "Revocado" : "Otorgado"} admin a ${uid}. El usuario debe volver a iniciar sesión.`);
