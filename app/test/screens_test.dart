import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:garantix/app/app_state.dart';
import 'package:garantix/domain/models.dart';
import 'package:garantix/main.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

Future<void> settle(WidgetTester t) async {
  for (var i = 0; i < 15; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

/// Abre cada pantalla nueva en un teléfono pequeño y verifica que se
/// muestre sin errores de diseño (desbordes) y con los textos clave.
void main() {
  setUpAll(() => initializeDateFormatting('es'));

  Future<AppState> open(WidgetTester t, String route) async {
    t.view.physicalSize = const Size(1080, 1920); // 360×640 lógicos
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    final s = demoState()
      ..consentVersion = consentVersionCurrent
      ..onboardingDone = true;
    await t.pumpWidget(GarantixApp(state: s));
    await s.auth.signInWithEmail('ana@ejemplo.com', 'segura1234');
    await settle(t);
    final ctx = t.element(find.byType(Scaffold).first);
    GoRouter.of(ctx).push(route);
    await settle(t);
    return s;
  }

  testWidgets('planes con precios nuevos y prueba gratis', (t) async {
    await open(t, '/plans');
    final sc = find.byType(Scrollable).first;
    expect(find.text('Prueba 7 días gratis'), findsOneWidget);
    for (final price in [
      r'$49 MXN / mes',
      r'$399 MXN / año',
      r'$79 MXN / mes',
    ]) {
      await t.scrollUntilVisible(find.text(price), 250, scrollable: sc);
      expect(find.text(price), findsOneWidget);
    }
    expect(
      find.textContaining('Equivale a \$16 MXN por persona'),
      findsOneWidget,
    );
    await t.scrollUntilVisible(
      find.text('Probar 7 días gratis'),
      250,
      scrollable: sc,
    );
    expect(find.text('Probar 7 días gratis'), findsOneWidget);
  });

  testWidgets('configuración: elegir días de aviso', (t) async {
    final s = await open(t, '/settings');
    await t.scrollUntilVisible(
      find.text('15 días'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await t.tap(find.text('15 días'));
    await settle(t);
    expect(s.reminderDays, [90, 30, 15, 7]);
    await t.scrollUntilVisible(
      find.text('Descargar mis datos'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Descargar mis datos'), findsOneWidget);
  });

  testWidgets('mi dinero separa confirmado de potencial', (t) async {
    await open(t, '/finance');
    expect(find.text('Dinero recuperado (confirmado)'), findsOneWidget);
    expect(find.text('Cubierto por garantía'), findsOneWidget);
    expect(find.textContaining('Gasto por categoría'), findsOneWidget);
  });

  testWidgets('mi familia sin plan Familiar invita a ver planes', (t) async {
    await open(t, '/family');
    expect(find.text('Ver planes'), findsOneWidget);
  });

  testWidgets('expediente: respuesta del comercio y cierre con monto', (
    t,
  ) async {
    final s = await open(t, '/claims');
    await s.saveClaim(
      Claim(
        id: '',
        productId: 'p2',
        description: 'No enfría',
        remedy: ClaimRemedy.refund,
        status: ClaimStatus.submitted,
        createdAt: DateTime(2026, 12, 1),
        letter: 'Carta de prueba',
      ),
    );
    await settle(t);
    await t.tap(find.text('Ver expediente'));
    await settle(t);
    expect(find.text('Expediente'), findsOneWidget);
    await t.tap(find.text('Me la aceptaron'));
    await settle(t);
    await t.enterText(find.byType(TextField).at(0), 'Me devolvieron el dinero');
    await t.enterText(find.byType(TextField).at(1), '32490');
    await t.tap(find.text('Guardar'));
    await settle(t);
    expect(s.claims.single.status, ClaimStatus.resolved);
    expect(s.claims.single.recoveredAmount, 32490);
    expect(s.finance.recoveredConfirmed, 32490);
    expect(find.textContaining('Recuperaste'), findsOneWidget);
  });

  testWidgets('producto con plazo de devolución muestra la alerta', (t) async {
    final s = await open(t, '/home');
    final p = s.productById('p4')!;
    await s.saveProduct(
      p.copyWith(
        purchaseDate: DateTime.now().subtract(const Duration(days: 27)),
        returnPolicy: const ReturnPolicy(
          days: 30,
          source: WarrantySource.userConfirmed,
        ),
      ),
    );
    await settle(t);
    expect(s.productById('p4')!.returnPolicy?.days, 30);
    expect(find.textContaining('para devolver'), findsOneWidget);
  });

  testWidgets('asistente: botones, seguimiento y nueva conversación', (
    t,
  ) async {
    await open(t, '/assistant');
    Future<void> center(Finder f) async {
      await Scrollable.ensureVisible(t.element(f), alignment: 0.5);
      await t.pump();
    }

    expect(find.byType(ActionChip), findsNWidgets(9));
    final chip = find.text('Perdí mi ticket, ¿todavía tengo garantía?');
    await center(chip);
    await t.tap(chip);
    await settle(t);
    expect(find.textContaining('Si perdiste el ticket'), findsOneWidget);
    // Botones de seguimiento después de la respuesta.
    expect(find.byType(ActionChip), findsNWidgets(3));
    await center(find.byType(ActionChip).first);
    await t.tap(find.byType(ActionChip).first);
    await settle(t);
    expect(find.textContaining('Toca "Escanear un ticket"'), findsOneWidget);
    await t.tap(find.byTooltip('Nueva conversación'));
    await settle(t);
    expect(find.byType(ActionChip), findsNWidgets(9));
    expect(t.takeException(), isNull);
  });
}
