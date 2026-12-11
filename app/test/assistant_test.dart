import 'package:flutter_test/flutter_test.dart';
import 'package:garantix/domain/assistant.dart';
import 'package:garantix/domain/assistant_kb.dart';
import 'package:garantix/domain/models.dart';
import 'package:intl/date_symbol_data_local.dart';

Product make(
  String name,
  int? months, {
  String brand = 'Oster',
  DateTime? bought,
}) => Product(
  id: name,
  name: name,
  brand: brand,
  category: ProductCategory.appliances,
  price: 1000,
  store: 'Walmart',
  purchaseDate: bought ?? DateTime(2026, 1, 31),
  warranty: WarrantyInfo(
    months: months,
    source: months == null ? WarrantySource.unknown : WarrantySource.receipt,
  ),
);

void main() {
  setUpAll(() => initializeDateFormatting('es'));
  final now = DateTime(2026, 12, 11);

  test('cada pregunta de ejemplo cae en su propio tema', () {
    for (final t in kbTopics) {
      final q = kbQuestions[t.id]!;
      final best = kbTopics.reduce(
        (a, b) => topicScore(q, b) > topicScore(q, a) ? b : a,
      );
      expect(best.id, t.id, reason: q);
    }
  });

  test('ningún botón de sugerencia da la respuesta de "no entendí"', () {
    for (final q in kbQuestions.values) {
      final r = localReply(q, const [], now: now);
      expect(kbFallbacks, isNot(contains(r.text)), reason: q);
      expect(r.suggestions, isNotEmpty, reason: q);
      expect(r.suggestions, isNot(contains(q)), reason: q);
    }
  });

  test('entiende errores de dedo y sin acentos', () {
    expect(
      localReply('se me perdio el tiket', const []).text,
      contains('perdiste el ticket'),
    );
    expect(
      localReply('mi licuadora no prende', const []).text,
      contains('art. 92'),
    );
    expect(
      localReply('cuanto tarda el servisio tecnico', const []).text,
      contains('art. 81'),
    );
  });

  test('no repite el mismo mensaje cuando no entiende', () {
    final history = <ChatTurn>[];
    final seen = <String>{};
    for (var i = 0; i < kbFallbacks.length; i++) {
      final r = localReply('asdf qwerty', const [], history: history);
      expect(seen.add(r.text), isTrue, reason: 'intento $i repitió');
      expect(r.suggestions, hasLength(4));
      history
        ..add(const ChatTurn(true, 'asdf qwerty'))
        ..add(ChatTurn(false, r.text));
    }
  });

  test('saluda y agradece', () {
    expect(localReply('Hola', const []).text, kbGreeting);
    expect(localReply('gracias!', const []).text, kbThanks);
  });

  test('no sugiere lo que ya se preguntó', () {
    final first = localReply(kbQuestions['remedios']!, const []);
    final follow = first.suggestions.first;
    final r = localReply(
      follow,
      const [],
      history: [
        ChatTurn(true, kbQuestions['remedios']!),
        ChatTurn(false, first.text, suggestions: first.suggestions),
      ],
    );
    expect(r.suggestions, isNot(contains(follow)));
    expect(r.suggestions, isNot(contains(kbQuestions['remedios'])));
  });

  test('producto mencionado: usa solo sus datos y no inventa', () {
    final r = localReply('cuanto le queda a mi licuadora', [
      make('Licuadora', null),
    ], now: now);
    expect(r.text, contains('no tengo una duración de garantía verificable'));
    final r2 = localReply('y mi Licuadora?', [make('Licuadora', 12)], now: now);
    expect(r2.text, contains('quedan 51 días'));
  });

  test('lista las garantías por vencer', () {
    final r = localReply('¿Qué garantías están por vencer?', [
      make('Licuadora', 12),
      make('Taladro', 36),
      make('Pantalla', null),
    ], now: now);
    expect(r.text, contains('Licuadora'));
    expect(r.text, isNot(contains('Taladro: quedan')));
    expect(r.text, contains('Sin plazo confirmado: Pantalla'));
  });

  test('aviso legal solo en temas legales', () {
    expect(
      localReply(kbQuestions['minimo']!, const []).text,
      contains(kbDisclaimer),
    );
    expect(
      localReply(kbQuestions['app_planes']!, const []).text,
      isNot(contains(kbDisclaimer)),
    );
  });
}
