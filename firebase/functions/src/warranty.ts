/**
 * Reglas de vencimiento del lado servidor (fuente de verdad para los
 * recordatorios push). Equivalente a app/lib/domain/warranty_logic.dart.
 */
/** Hitos de aviso que el usuario puede elegir y los que vienen activados. */
export const REMINDER_DAYS = [90, 60, 30, 15, 7, 1] as const;
export const DEFAULT_REMINDER_DAYS = [90, 30, 7] as const;
export const FREE_PRODUCT_LIMIT = 5;

export const WARRANTY_SOURCES = [
  "receipt",
  "manufacturerPolicy",
  "userConfirmed",
  "legalMinimum",
  "unknown",
] as const;

/** Fecha YYYY-MM-DD (calendario, sin zona) a partir de un ISO o YYYY-MM-DD. */
export function toDateOnly(iso: string): { y: number; m: number; d: number } | null {
  const match = /^(\d{4})-(\d{2})-(\d{2})/.exec(iso ?? "");
  if (!match) return null;
  return { y: +match[1], m: +match[2], d: +match[3] };
}

export function fmt(y: number, m: number, d: number): string {
  return `${y}-${String(m).padStart(2, "0")}-${String(d).padStart(2, "0")}`;
}

/** Suma meses respetando fin de mes (31 ene + 1 = 28/29 feb). */
export function addMonths(date: string, months: number): string | null {
  const p = toDateOnly(date);
  if (!p) return null;
  const total = p.y * 12 + (p.m - 1) + months;
  const y = Math.floor(total / 12);
  const m = (total % 12) + 1;
  const last = new Date(Date.UTC(y, m, 0)).getUTCDate();
  return fmt(y, m, Math.min(p.d, last));
}

/** Fecha de vencimiento o null si la duración no está confirmada. */
export function expiresOn(purchaseDate: string, months: number | null | undefined): string | null {
  if (months == null || !Number.isInteger(months) || months < 1 || months > 600) return null;
  return addMonths(purchaseDate, months);
}

export function addDays(date: string, days: number): string {
  const p = toDateOnly(date)!;
  const t = new Date(Date.UTC(p.y, p.m - 1, p.d + days));
  return fmt(t.getUTCFullYear(), t.getUTCMonth() + 1, t.getUTCDate());
}

/** Fechas de vencimiento que pueden disparar recordatorio hoy (hoy + cada hito posible). */
export function reminderTargets(today: string): Map<string, number> {
  return new Map(REMINDER_DAYS.map((d) => [addDays(today, d), d]));
}

/** Hoy en Ciudad de México como YYYY-MM-DD. */
export function todayInMexico(now = new Date()): string {
  return new Intl.DateTimeFormat("en-CA", {
    timeZone: "America/Mexico_City",
    year: "numeric",
    month: "2-digit",
    day: "2-digit",
  }).format(now);
}

/**
 * Hitos que el usuario tiene activos. Sin preferencia guardada se usan los
 * predeterminados; valores ajenos a REMINDER_DAYS se ignoran.
 */
export function userReminderDays(prefs: unknown): number[] {
  const p = (prefs ?? {}) as { reminders?: unknown; days?: unknown };
  if (p.reminders === false) return [];
  if (!Array.isArray(p.days)) return [...DEFAULT_REMINDER_DAYS];
  return REMINDER_DAYS.filter((d) => (p.days as unknown[]).includes(d));
}

export type Plan = "free" | "premiumMonthly" | "premiumAnnual" | "family";
export const PRICES_MXN: Record<Plan, number> = { free: 0, premiumMonthly: 49, premiumAnnual: 399, family: 79 };
/** Personas por plan Familiar (titular + 4). */
export const FAMILY_SEATS = 5;

/** Plan según el identificador de producto de la tienda. */
export function planFromProduct(productId: string | undefined | null): Plan {
  const id = productId ?? "";
  if (id.includes("family")) return "family";
  if (id.includes("annual")) return "premiumAnnual";
  return "premiumMonthly";
}

/**
 * Ingreso mensual recurrente estimado (precio de lista, antes de IVA y
 * comisiones de tienda) a partir de suscriptores activos que pagan.
 */
export function estimatedMrr(monthly: number, annual: number, family = 0): number {
  return Math.round(
    monthly * PRICES_MXN.premiumMonthly + (annual * PRICES_MXN.premiumAnnual) / 12 + family * PRICES_MXN.family,
  );
}

export function conversionRate(premium: number, total: number): number {
  return total === 0 ? 0 : Math.round((premium / total) * 10000) / 100;
}
