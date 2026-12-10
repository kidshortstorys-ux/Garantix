import 'package:flutter_test/flutter_test.dart';
import 'package:garantix/domain/consumer_rights.dart';
import 'package:garantix/domain/models.dart';
import 'package:garantix/domain/warranty_logic.dart';
import 'package:intl/date_symbol_data_local.dart';

Product make({
  int? months,
  DateTime? bought,
  double price = 1000,
  String name = 'Licuadora',
}) => Product(
  id: 'x',
  name: name,
  brand: 'Oster',
  category: ProductCategory.appliances,
  price: price,
  store: 'Walmart',
  purchaseDate: bought ?? DateTime(2026, 1, 31),
  warranty: WarrantyInfo(
    months: months,
    source: months == null ? WarrantySource.unknown : WarrantySource.receipt,
  ),
);

void main() {
  setUpAll(() => initializeDateFormatting('es'));

  group('addMonths', () {
    test('respeta fin de mes', () {
      expect(addMonths(DateTime(2026, 1, 31), 1), DateTime(2026, 2, 28));
      expect(addMonths(DateTime(2028, 1, 31), 1), DateTime(2028, 2, 29));
      expect(addMonths(DateTime(2026, 11, 15), 3), DateTime(2027, 2, 15));
      expect(addMonths(DateTime(2026, 3, 10), 24), DateTime(2028, 3, 10));
    });
  });

  group('estado de garantía', () {
    final now = DateTime(2026, 12, 10);
    test('sin duración => por confirmar, sin fecha inventada', () {
      final p = make(months: null);
      expect(expiryDate(p), isNull);
      expect(daysLeft(p, now: now), isNull);
      expect(statusOf(p, now: now), WarrantyStatus.unconfirmed);
      expect(p.warranty.isVerified, isFalse);
    });
    test('activa, por vencer y vencida', () {
      expect(statusOf(make(months: 24), now: now), WarrantyStatus.active);
      expect(
        statusOf(make(months: 12, bought: DateTime(2026, 2, 1)), now: now),
        WarrantyStatus.expiringSoon,
      );
      expect(statusOf(make(months: 6), now: now), WarrantyStatus.expired);
    });
    test('días restantes exactos', () {
      final p = make(months: 12, bought: DateTime(2026, 1, 10));
      expect(daysLeft(p, now: DateTime(2026, 12, 10)), 31);
      expect(daysLeft(p, now: DateTime(2027, 1, 10)), 0);
    });
  });

  group('recordatorios 90/30/7', () {
    final p = make(
      months: 12,
      bought: DateTime(2026, 1, 10),
    ); // vence 2027-01-10
    test('hito que corresponde hoy', () {
      expect(reminderDue(p, now: DateTime(2026, 10, 12)), 90);
      expect(reminderDue(p, now: DateTime(2026, 12, 11)), 30);
      expect(reminderDue(p, now: DateTime(2027, 1, 3)), 7);
      expect(reminderDue(p, now: DateTime(2026, 12, 12)), isNull);
    });
    test('solo programa recordatorios futuros', () {
      final r = upcomingReminders(p, now: DateTime(2026, 12, 10));
      expect(r.map((e) => e.days), [30, 7]);
      expect(upcomingReminders(make(months: null)), isEmpty);
    });
  });

  group('plan y negocio', () {
    test('límite de 5 productos en Free', () {
      expect(canAddProduct(Plan.free, 4), isTrue);
      expect(canAddProduct(Plan.free, 5), isFalse);
      expect(canAddProduct(Plan.premiumMonthly, 500), isTrue);
    });
    test('ahorro anual = 289 MXN', () => expect(annualSavingsMxn(), 289));
    test('resumen de cartera', () {
      final now = DateTime(2026, 12, 10);
      final s = PortfolioSummary.of([
        make(months: 24, price: 100),
        make(months: 6, price: 50),
        make(months: null, price: 25),
      ], now: now);
      expect(s.totalValue, 175);
      expect([s.active, s.expired, s.unconfirmed], [1, 1, 1]);
    });
  });

  test('búsqueda sin acentos y por varios términos', () {
    final list = [make(name: 'Cámara réflex'), make(name: 'Licuadora')];
    expect(searchProducts(list, 'camara').single.name, 'Cámara réflex');
    expect(searchProducts(list, 'oster walmart').length, 2);
    expect(searchProducts(list, 'tv'), isEmpty);
  });

  group('asistente local y carta', () {
    test('no inventa garantía cuando no hay dato', () {
      final a = localAnswer('cuanto le queda a mi licuadora', [
        make(months: null),
      ]);
      expect(a, contains('no tengo una duración de garantía verificable'));
    });
    test('cita el mínimo legal', () {
      expect(
        localAnswer('¿cuál es el plazo mínimo?', const []),
        contains('90 días'),
      );
    });
    test('carta incluye datos de compra y fundamento', () {
      final c = claimLetter(
        product: make(months: 12),
        customerName: 'Ana López',
        problem: 'No enciende',
        remedy: ClaimRemedy.replacement,
        today: DateTime(2026, 12, 10),
      );
      expect(c, contains('Ana López'));
      expect(c, contains('Walmart'));
      expect(c, contains('92 Ter'));
      expect(c, contains('reposición del producto'));
    });
  });

  test('serialización ida y vuelta', () {
    final p = make(months: 18);
    final back = Product.fromMap('x', p.toMap());
    expect(back.warranty.months, 18);
    expect(back.warranty.source, WarrantySource.receipt);
    expect(back.purchaseDate, p.purchaseDate);
  });
}
