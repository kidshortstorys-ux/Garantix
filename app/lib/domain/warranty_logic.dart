/// Reglas de negocio puras: vencimientos, estados, recordatorios y límites
/// del plan. Se replican en `firebase/functions/src/warranty.ts` (servidor),
/// que es la fuente de verdad para los recordatorios push.
library;

import 'models.dart';

/// Días antes del vencimiento en que se envían recordatorios.
const reminderMilestones = [90, 30, 7];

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

/// Hito de recordatorio que corresponde hoy (90, 30 o 7), si aplica.
int? reminderDue(Product p, {DateTime? now}) {
  final d = daysLeft(p, now: now);
  if (d == null) return null;
  return reminderMilestones.contains(d) ? d : null;
}

/// Fechas en que deben dispararse los recordatorios locales futuros.
List<({int days, DateTime at})> upcomingReminders(Product p, {DateTime? now}) {
  final exp = expiryDate(p);
  if (exp == null) return const [];
  final today = _dateOnly(now ?? DateTime.now());
  return [
    for (final m in reminderMilestones)
      if (!exp.subtract(Duration(days: m)).isBefore(today))
        (days: m, at: exp.subtract(Duration(days: m))),
  ];
}

bool canAddProduct(Plan plan, int currentCount) =>
    plan.isPremium || currentCount < freePlanProductLimit;

/// Ahorro anual del plan anual frente a 12 meses del mensual.
int annualSavingsMxn() =>
    Plan.premiumMonthly.priceMxn * 12 - Plan.premiumAnnual.priceMxn;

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
