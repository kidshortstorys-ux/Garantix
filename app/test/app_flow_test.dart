import 'package:flutter_test/flutter_test.dart';
import 'package:garantix/data/demo_backend.dart';
import 'package:garantix/domain/models.dart';
import 'package:garantix/main.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

Future<void> settle(WidgetTester t) async {
  for (var i = 0; i < 20; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUpAll(() => initializeDateFormatting('es'));

  testWidgets('registro → tutorial → panel → producto → reclamación', (
    t,
  ) async {
    t.view.physicalSize = const Size(1170, 2532);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);

    final state = demoState();
    await t.pumpWidget(GarantixApp(state: state));
    await settle(t);

    // 1. Bienvenida
    expect(find.text('Protege lo que compras.'), findsOneWidget);
    await t.tap(find.text('Ya tengo cuenta'));
    await settle(t);

    // 2. Inicio de sesión con validación
    await t.tap(find.byKey(const Key('submit')));
    await settle(t);
    expect(find.text('Correo inválido'), findsOneWidget);
    await t.enterText(find.byKey(const Key('email')), 'ana@ejemplo.com');
    await t.enterText(find.byKey(const Key('password')), 'segura1234');
    await t.tap(find.byKey(const Key('submit')));
    await settle(t);

    // 3. Consentimiento (obligatorio antes de usar la app)
    expect(find.text('Antes de empezar'), findsOneWidget);
    final accept = find.byKey(const Key('consent-accept'));
    await t.scrollUntilVisible(
      accept,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(t.widget<FilledButton>(accept).onPressed, isNull);
    await t.tap(find.byKey(const Key('consent-privacy')));
    await t.tap(find.byKey(const Key('consent-terms')));
    await t.pump();
    await t.tap(accept);
    await settle(t);
    expect(state.hasConsent, isTrue);

    // 4. Tutorial
    expect(find.text('Escanea tu ticket'), findsOneWidget);
    await t.tap(find.text('Omitir'));
    await settle(t);

    // 4. Panel principal
    expect(find.text('Valor total registrado'), findsOneWidget);
    expect(find.text('Escanear un ticket'), findsOneWidget);
    expect(find.textContaining('Modo demo local'), findsOneWidget);
    expect(find.text('Asistente'), findsWidgets);

    // 6. Mis productos + búsqueda
    await t.tap(find.text('Productos').last);
    await settle(t);
    await t.enterText(find.byType(TextField).first, 'refri');
    await settle(t);
    expect(find.text('Refrigerador French Door'), findsOneWidget);
    expect(find.text('iPhone 16 Pro'), findsNothing);

    // 7. Detalle
    await t.tap(find.text('Refrigerador French Door'));
    await settle(t);
    expect(find.text('Datos de compra'), findsOneWidget);
    await t.scrollUntilVisible(
      find.text('Impresa en el comprobante'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Impresa en el comprobante'), findsOneWidget);

    // 12. Reclamación desde el detalle
    await t.scrollUntilVisible(
      find.text('Iniciar reclamación'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await t.tap(find.text('Iniciar reclamación'));
    await settle(t);
    await t.enterText(
      find.byType(TextField).first,
      'El compresor dejó de enfriar.',
    );
    await t.tap(find.text('Generar solicitud'));
    await settle(t);
    expect(find.textContaining('92 Ter'), findsOneWidget);
    await t.scrollUntilVisible(
      find.text('Guardar y seguir'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await t.tap(find.text('Guardar y seguir'));
    await settle(t);
    expect(state.claims.single.status, ClaimStatus.draft);
    expect(state.claims.single.letter, contains('92 Ter'));
  });

  testWidgets('avisos configurables y exportación de datos', (t) async {
    final state = demoState();
    await state.auth.signInWithEmail('a@b.mx', '12345678');
    await t.pump();
    expect(state.reminderDays, [90, 30, 7]);
    state.setReminderDay(1, true);
    state.setReminderDay(30, false);
    state.setReminderDay(5, true); // no permitido: se ignora
    expect(state.reminderDays, [90, 7, 1]);
    final json = state.exportJson();
    expect(json, contains('"diasDeAviso"'));
    expect(json, contains('iPhone 16 Pro'));
  });

  testWidgets('el plan Free bloquea el sexto producto', (t) async {
    final store = DemoStore();
    final state = demoState(store: store);
    await t.pumpWidget(GarantixApp(state: state));
    await settle(t);
    await state.auth.signInWithEmail('a@b.mx', '12345678');
    await settle(t);
    expect(state.products.length, 4);
    await state.saveProduct(state.products.first.copyWith(id: ''));
    await settle(t);
    expect(state.products.length, 5);
    expect(state.canAddProduct, isFalse);
    expect(
      () => state.saveProduct(state.products.first.copyWith(id: '')),
      throwsStateError,
    );
  });

  testWidgets('el escaneo con IA no se simula sin backend', (t) async {
    final state = demoState();
    expect(state.ai.isConfigured, isFalse);
    expect(() => state.ai.scanReceipt('x'), throwsA(isA<Exception>()));
    expect(
      () => state.billing.purchase(Plan.premiumAnnual),
      throwsA(isA<Exception>()),
    );
  });

  testWidgets('eliminar cuenta borra todos los datos', (t) async {
    final store = DemoStore();
    final state = demoState(store: store);
    await state.auth.signInWithEmail('a@b.mx', '12345678');
    await state.auth.deleteAccount();
    expect(store.products, isEmpty);
    expect(store.user, isNull);
  });
}
