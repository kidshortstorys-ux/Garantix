import 'package:flutter_test/flutter_test.dart';
import 'package:garantix/domain/consumer_rights.dart';
import 'package:garantix/domain/models.dart';
import 'package:garantix/domain/warranty_logic.dart';
import 'package:garantix/services/claim_pdf.dart';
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
    test('hitos elegidos por el usuario (90/60/30/15/7/1)', () {
      final r = upcomingReminders(
        p,
        now: DateTime(2026, 12, 10),
        milestones: [1, 15, 60],
      );
      expect(r.map((e) => e.days), [15, 1]);
      expect(r.last.at, DateTime(2027, 1, 9));
      expect(
        reminderDue(
          p,
          now: DateTime(2027, 1, 9),
          milestones: allReminderMilestones,
        ),
        1,
      );
      expect(milestonesLabel([7, 90, 30]), '90, 30 y 7 días');
      expect(milestonesLabel([1]), '1 día');
    });
  });

  group('plazo de devolución', () {
    final p = make(months: 12, bought: DateTime(2026, 12, 1)).copyWith(
      returnPolicy: const ReturnPolicy(
        days: 30,
        source: WarrantySource.receipt,
        evidenceNote: 'CAMBIOS 30 DIAS',
      ),
    );
    test('fecha límite y días restantes', () {
      expect(returnDeadline(p), DateTime(2026, 12, 31));
      expect(returnDaysLeft(p, now: DateTime(2026, 12, 28)), 3);
      expect(returnDeadline(make(months: 12)), isNull);
    });
    test('alerta solo si el plazo sigue abierto y está cerca', () {
      expect(returnsClosingSoon([p], now: DateTime(2026, 12, 10)), isEmpty);
      expect(returnsClosingSoon([p], now: DateTime(2026, 12, 28)), [p]);
      expect(returnsClosingSoon([p], now: DateTime(2027, 1, 2)), isEmpty);
    });
    test('se guarda y se lee', () {
      final back = Product.fromMap('x', p.toMap());
      expect(back.returnPolicy?.days, 30);
      expect(back.returnPolicy?.evidenceNote, 'CAMBIOS 30 DIAS');
      expect(p.copyWith(clearReturnPolicy: true).returnPolicy, isNull);
    });
  });

  group('plan y negocio', () {
    test('límite de 5 productos en Free', () {
      expect(canAddProduct(Plan.free, 4), isTrue);
      expect(canAddProduct(Plan.free, 5), isFalse);
      expect(canAddProduct(Plan.premiumMonthly, 500), isTrue);
    });
    test('precios: 49 / 399 / 79 y ahorro anual de 189 MXN', () {
      expect(Plan.premiumMonthly.priceMxn, 49);
      expect(Plan.premiumAnnual.priceMxn, 399);
      expect(Plan.family.priceMxn, 79);
      expect(Plan.family.seats, 5);
      expect(annualSavingsMxn(), 189);
      expect(Plan.family.isPremium, isTrue);
      expect(canAddProduct(Plan.family, 50), isTrue);
    });
    test('identificadores de tienda', () {
      for (final p in Plan.values.where((p) => p.isPremium)) {
        expect(Plan.fromStoreProduct(p.storeProductId!), p);
      }
    });
    test('panel financiero: confirmado vs potencial', () {
      final now = DateTime(2026, 12, 10);
      final a = make(months: 24, price: 1000).copyWith(id: 'a');
      final b = make(months: 6, price: 500).copyWith(id: 'b');
      final c = make(
        months: 24,
        price: 200,
      ).copyWith(id: 'c', category: ProductCategory.phones);
      Claim claim(String pid, ClaimStatus st, double? amount) => Claim(
        id: pid,
        productId: pid,
        description: 'x',
        remedy: ClaimRemedy.refund,
        status: st,
        createdAt: now,
        recoveredAmount: amount,
      );
      final f = FinanceSummary.of(
        [a, b, c],
        [
          claim('b', ClaimStatus.resolved, 450),
          claim('c', ClaimStatus.submitted, null),
          claim('a', ClaimStatus.rejected, null),
        ],
        now: now,
      );
      expect(f.totalSpent, 1700);
      expect(f.recoveredConfirmed, 450);
      expect(f.coveredValue, 1200);
      expect(f.inClaimValue, 200);
      expect(f.byCategory.keys.first, ProductCategory.appliances);
      expect(f.byCategory[ProductCategory.phones], 200);
    });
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

  test('reclamación: bitácora del comercio, evidencia y monto', () {
    final c =
        Claim(
              id: 'c1',
              productId: 'x',
              description: 'No enciende',
              remedy: ClaimRemedy.repair,
              status: ClaimStatus.submitted,
              createdAt: DateTime(2026, 12, 1),
              letter: 'Carta',
            )
            .withMerchantResponse('Piden 10 días para diagnóstico')
            .copyWith(evidencePaths: ['users/u/receipts/1.jpg'])
            .withStatus(ClaimStatus.resolved, 'Cambio de producto')
            .copyWith(recoveredAmount: 1200);
    final back = Claim.fromMap('c1', c.toMap());
    expect(back.history.first.fromMerchant, isTrue);
    expect(back.history.last.status, ClaimStatus.resolved);
    expect(back.evidencePaths, hasLength(1));
    expect(back.recoveredAmount, 1200);
    expect(back.letter, 'Carta');
    expect(back.isClosed, isTrue);
  });

  test('PDF de reclamación se genera con caracteres especiales', () async {
    final bytes = await buildClaimPdf(
      claim: Claim(
        id: 'c',
        productId: 'x',
        description: 'La pantalla “parpadea” — desde ayer…',
        remedy: ClaimRemedy.replacement,
        status: ClaimStatus.draft,
        createdAt: DateTime(2026, 12, 1),
        history: [
          ClaimEvent(DateTime(2026, 12, 1), ClaimStatus.draft, 'Inicio'),
        ],
        letter: 'Señores: solicito la reposición • gracias 🙂',
      ),
      product: make(months: 12),
      customerName: 'Ana Núñez',
    );
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    expect(pdfSafe('“a” — b…🙂'), '"a" - b...?');
    expect(pdfLegalDisclaimer, contains('No es asesoría legal'));
  });

  test('serialización ida y vuelta', () {
    final p = make(months: 18);
    final back = Product.fromMap('x', p.toMap());
    expect(back.warranty.months, 18);
    expect(back.warranty.source, WarrantySource.receipt);
    expect(back.purchaseDate, p.purchaseDate);
  });
}
