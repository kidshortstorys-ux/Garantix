/// Reglas de negocio puras: vencimientos, estados, recordatorios y límites
/// del plan. Se replican en `firebase/functions/src/warranty.ts` (servidor),
/// que es la fuente de verdad para los recordatorios push.
library;

import 'models.dart';

/// Hitos de aviso que el usuario puede elegir (días antes del vencimiento).
const allReminderMilestones = [90, 60, 30, 15, 7, 1];

/// Hitos activados por defecto.
const defaultReminderMilestones = [90, 30, 7];

/// Compatibilidad: hitos por defecto.
const reminderMilestones = defaultReminderMilestones;

/// Texto amigable para una lista de hitos: "90, 30 y 7 días".
String milestonesLabel(Iterable<int> days) {
  final l = [...days]..sort((a, b) => b.compareTo(a));
  if (l.isEmpty) return 'Sin avisos';
  if (l.length == 1) return l.first == 1 ? '1 día' : '${l.first} días';
  return '${l.take(l.length - 1).join(', ')} y ${l.last} ${l.last == 1 ? 'día' : 'días'}';
}

/// Límite de productos del plan gratuito.
const freePlanProductLimit = 5;

enum WarrantyStatus { active, expiringSoon, expired, unconfirmed }

DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// Suma meses de calendario respetando fin de mes (31 ene + 1 mes = 28/29 feb).
DateTime addMonths(DateTime date, int months) {
  final totalMonths = date.year * 12 + (date.month - 1) + months;
  final year = totalMonths ~/ 12;
  final month = totalMonths % 12 + 1;
  final lastDay = DateTime(year, month + 1, 0).day;
  final day = date.day > lastDay ? lastDay : date.day;
  return DateTime(year, month, day);
}

/// Fecha de vencimiento, o `null` si la duración no está confirmada.
DateTime? expiryDate(Product p) {
  final m = p.warranty.months;
  if (m == null) return null;
  return addMonths(_dateOnly(p.purchaseDate), m);
}

/// Días restantes (negativo si ya venció). `null` si no hay duración.
int? daysLeft(Product p, {DateTime? now}) {
  final exp = expiryDate(p);
  if (exp == null) return null;
  return exp.difference(_dateOnly(now ?? DateTime.now())).inDays;
}

WarrantyStatus statusOf(Product p, {DateTime? now, int soonDays = 90}) {
  final d = daysLeft(p, now: now);
  if (d == null) return WarrantyStatus.unconfirmed;
  if (d < 0) return WarrantyStatus.expired;
  if (d <= soonDays) return WarrantyStatus.expiringSoon;
  return WarrantyStatus.active;
}

/// Progreso consumido de la garantía, 0..1.
double consumedFraction(Product p, {DateTime? now}) {
  final exp = expiryDate(p);
  if (exp == null) return 0;
  final total = exp.difference(_dateOnly(p.purchaseDate)).inDays;
  if (total <= 0) return 1;
  final used = _dateOnly(now ?? DateTime.now())
      .difference(_dateOnly(p.purchaseDate))
      .inDays;
  return (used / total).clamp(0, 1).toDouble();
}

/// Hito de recordatorio que corresponde hoy, si aplica.
int? reminderDue(
  Product p, {
  DateTime? now,
  Iterable<int> milestones = defaultReminderMilestones,
}) {
  final d = daysLeft(p, now: now);
  if (d == null) return null;
  return milestones.contains(d) ? d : null;
}

/// Fechas en que deben dispararse los recordatorios locales futuros.
List<({int days, DateTime at})> upcomingReminders(
  Product p, {
  DateTime? now,
  Iterable<int> milestones = defaultReminderMilestones,
}) {
  final exp = expiryDate(p);
  if (exp == null) return const [];
  final today = _dateOnly(now ?? DateTime.now());
  final sorted = [...milestones]..sort((a, b) => b.compareTo(a));
  return [
    for (final m in sorted)
      if (!exp.subtract(Duration(days: m)).isBefore(today))
        (days: m, at: exp.subtract(Duration(days: m))),
  ];
}

/// Último día para devolver o cambiar en tienda; `null` si no hay plazo
/// impreso o confirmado por el usuario.
DateTime? returnDeadline(Product p) {
  final r = p.returnPolicy;
  if (r == null) return null;
  return _dateOnly(p.purchaseDate).add(Duration(days: r.days));
}

/// Días que quedan para devolver (negativo si ya pasó).
int? returnDaysLeft(Product p, {DateTime? now}) {
  final d = returnDeadline(p);
  if (d == null) return null;
  return _dateOnly(d).difference(_dateOnly(now ?? DateTime.now())).inDays;
}

/// Productos cuyo plazo de devolución sigue abierto y vence en [withinDays].
List<Product> returnsClosingSoon(
  Iterable<Product> products, {
  DateTime? now,
  int withinDays = 7,
}) {
  final l = [
    for (final p in products)
      if ((returnDaysLeft(p, now: now) ?? -1) case final d
          when d >= 0 && d <= withinDays)
        p,
  ];
  l.sort(
    (a, b) =>
        returnDaysLeft(a, now: now)!.compareTo(returnDaysLeft(b, now: now)!),
  );
  return l;
}

bool canAddProduct(Plan plan, int currentCount) =>
    plan.isPremium || currentCount < freePlanProductLimit;

/// Ahorro anual del plan anual frente a 12 meses del mensual.
int annualSavingsMxn() =>
    Plan.premiumMonthly.priceMxn * 12 - Plan.premiumAnnual.priceMxn;

/// Panel financiero. Distingue lo CONFIRMADO (dinero que el usuario dice
/// haber recuperado) de lo POTENCIAL (valor aún cubierto por garantía), que
/// no es un ahorro real hasta que se haga efectiva una reclamación.
class FinanceSummary {
  const FinanceSummary({
    required this.totalSpent,
    required this.recoveredConfirmed,
    required this.coveredValue,
    required this.inClaimValue,
    required this.byCategory,
    required this.resolvedClaims,
  });

  final double totalSpent;
  final double recoveredConfirmed;
  final double coveredValue;
  final double inClaimValue;
  final Map<ProductCategory, double> byCategory;
  final int resolvedClaims;

  factory FinanceSummary.of(
    List<Product> products,
    List<Claim> claims, {
    DateTime? now,
  }) {
    final byCat = <ProductCategory, double>{};
    var spent = 0.0, covered = 0.0, inClaim = 0.0, recovered = 0.0;
    var resolved = 0;
    final byId = {for (final p in products) p.id: p};
    for (final p in products) {
      spent += p.price;
      byCat[p.category] = (byCat[p.category] ?? 0) + p.price;
      final st = statusOf(p, now: now);
      if (st == WarrantyStatus.active || st == WarrantyStatus.expiringSoon) {
        covered += p.price;
      }
    }
    for (final c in claims) {
      if (c.status == ClaimStatus.resolved) {
        resolved++;
        recovered += c.recoveredAmount ?? 0;
      } else if (!c.isClosed) {
        inClaim += byId[c.productId]?.price ?? 0;
      }
    }
    final sorted = Map.fromEntries(
      byCat.entries.toList()..sort((a, b) => b.value.compareTo(a.value)),
    );
    return FinanceSummary(
      totalSpent: spent,
      recoveredConfirmed: recovered,
      coveredValue: covered,
      inClaimValue: inClaim,
      byCategory: sorted,
      resolvedClaims: resolved,
    );
  }
}

class PortfolioSummary {
  const PortfolioSummary({
    required this.totalValue,
    required this.active,
    required this.expiringSoon,
    required this.expired,
    required this.unconfirmed,
  });
  final double totalValue;
  final int active;
  final int expiringSoon;
  final int expired;
  final int unconfirmed;

  factory PortfolioSummary.of(Iterable<Product> products, {DateTime? now}) {
    var total = 0.0, a = 0, s = 0, e = 0, u = 0;
    for (final p in products) {
      total += p.price;
      switch (statusOf(p, now: now)) {
        case WarrantyStatus.active:
          a++;
        case WarrantyStatus.expiringSoon:
          s++;
        case WarrantyStatus.expired:
          e++;
        case WarrantyStatus.unconfirmed:
          u++;
      }
    }
    return PortfolioSummary(
      totalValue: total,
      active: a,
      expiringSoon: s,
      expired: e,
      unconfirmed: u,
    );
  }

  /// Garantías vigentes (incluye las próximas a vencer).
  int get activeIncludingSoon => active + expiringSoon;
}

/// Búsqueda tolerante: sin acentos, por nombre, marca, tienda, modelo o categoría.
String normalize(String s) {
  const from = 'áéíóúüñÁÉÍÓÚÜÑ';
  const to = 'aeiouunAEIOUUN';
  final b = StringBuffer();
  for (final ch in s.split('')) {
    final i = from.indexOf(ch);
    b.write(i >= 0 ? to[i] : ch);
  }
  return b.toString().toLowerCase();
}

List<Product> searchProducts(List<Product> all, String query) {
  final terms = normalize(query)
      .split(RegExp(r'\s+'))
      .where((t) => t.isNotEmpty);
  if (terms.isEmpty) return all;
  return all.where((p) {
    final hay = normalize(
      [p.name, p.brand, p.model ?? '', p.store, p.category.label].join(' '),
    );
    return terms.every(hay.contains);
  }).toList();
}
