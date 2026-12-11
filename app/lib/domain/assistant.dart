/// Asistente de Garantix: tipos de conversación y respuestas sin IA.
///
/// El modo sin IA busca el tema por palabras clave (sin acentos y tolerante
/// a errores de dedo) en la base de `assistant_kb.dart`. Nunca inventa
/// plazos: solo cita la ley o los datos que el usuario registró.
library;

import 'package:intl/intl.dart';

import 'assistant_kb.dart';
import 'models.dart';
import 'warranty_logic.dart';

/// Un mensaje de la conversación.
class ChatTurn {
  const ChatTurn(this.fromUser, this.text, {this.suggestions = const []});
  final bool fromUser;
  final String text;

  /// Preguntas de seguimiento que se muestran como botones.
  final List<String> suggestions;
}

/// Respuesta del asistente.
class AssistantReply {
  const AssistantReply(this.text, {this.suggestions = const []});
  final String text;
  final List<String> suggestions;
}

/// Botones del inicio del chat.
List<String> get starterQuestions => [
  for (final id in kbStart) kbQuestions[id]!,
];

String _clean(String s) =>
    normalize(s)
        .replaceAll(RegExp(r'[^a-z0-9 ]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();

int _lev(String a, String b) {
  if ((a.length - b.length).abs() > 1) return 9;
  var prev = List<int>.generate(b.length + 1, (i) => i);
  for (var i = 1; i <= a.length; i++) {
    final cur = <int>[i];
    for (var j = 1; j <= b.length; j++) {
      final cost = a[i - 1] == b[j - 1] ? 0 : 1;
      final v = [prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + cost];
      cur.add(v.reduce((x, y) => x < y ? x : y));
    }
    prev = cur;
  }
  return prev.last;
}

bool _wordMatch(String tok, String kw) =>
    tok == kw ||
    (kw.length >= 6 &&
        tok.length >= 6 &&
        tok.substring(0, 6) == kw.substring(0, 6)) ||
    (kw.length >= 5 && tok.length >= 5 && _lev(tok, kw) <= 1);

/// Puntaje de un tema: frases completas valen por cada palabra; cada palabra
/// de la pregunta suma una sola vez.
int topicScore(String question, KbTopic t) {
  final q = _clean(question);
  final toks = q.split(' ').where((w) => w.isNotEmpty).toList();
  final pad = ' $q ';
  var s = 0;
  final singles = <String>[];
  for (final kw in t.keywords) {
    if (kw.contains(' ')) {
      if (pad.contains(' $kw ')) s += kw.split(' ').length;
    } else {
      singles.add(kw);
    }
  }
  for (final tok in toks) {
    if (singles.any((kw) => _wordMatch(tok, kw))) s++;
  }
  return s;
}

const _greetings = {
  'hola',
  'buenas',
  'buenos',
  'hey',
  'saludos',
  'que tal',
  'buen dia',
};
const _thanks = {
  'gracias',
  'muchas gracias',
  'grax',
  'thanks',
  'perfecto gracias',
};

String _productLine(Product p, DateTime now) {
  final df = DateFormat("d 'de' MMMM 'de' y", 'es');
  final d = daysLeft(p, now: now);
  final buf = StringBuffer();
  if (d == null) {
    buf.write(
      '• ${p.name}: no tengo una duración de garantía verificable. '
      'Revisa tu póliza o el comprobante y confírmala en el detalle del producto.',
    );
  } else if (d < 0) {
    buf.write(
      '• ${p.name}: la garantía registrada venció hace ${-d} días '
      '(${p.warranty.source.label.toLowerCase()}).',
    );
  } else {
    buf.write(
      '• ${p.name}: quedan $d días de garantía, vence el '
      '${df.format(expiryDate(p)!)} (${p.warranty.source.label.toLowerCase()}).',
    );
  }
  final r = returnDaysLeft(p, now: now);
  if (r != null && r >= 0) {
    buf.write(' Te quedan $r días para devolverlo según tu comprobante.');
  }
  return buf.toString();
}

String _dueList(List<Product> products, DateTime now) {
  if (products.isEmpty) {
    return 'Todavía no tienes productos registrados. Escanea un ticket para '
        'empezar y te diré cuánto le queda a cada garantía.';
  }
  final soon =
      products
          .where((p) => statusOf(p, now: now) == WarrantyStatus.expiringSoon)
          .toList()
        ..sort(
          (a, b) => daysLeft(a, now: now)!.compareTo(daysLeft(b, now: now)!),
        );
  final unconfirmed = products.where(
    (p) => statusOf(p, now: now) == WarrantyStatus.unconfirmed,
  );
  final b = StringBuffer();
  if (soon.isEmpty) {
    b.writeln('Ninguna de tus garantías vence en los próximos 90 días.');
  } else {
    b.writeln('Por vencer en los próximos 90 días:');
    for (final p in soon.take(5)) {
      b.writeln(_productLine(p, now));
    }
  }
  if (unconfirmed.isNotEmpty) {
    b.write(
      '\nSin plazo confirmado: ${unconfirmed.map((p) => p.name).take(5).join(', ')}. '
      'Confírmalo con la póliza para activar los avisos.',
    );
  }
  return b.toString().trim();
}

List<String> _followUps(Iterable<KbTopic> used, Set<String> asked) {
  final out = <String>[];
  for (final t in used) {
    for (final id in t.next) {
      final q = kbQuestions[id]!;
      if (!asked.contains(_clean(q)) && !out.contains(q)) out.add(q);
    }
  }
  return out.take(3).toList();
}

/// Respuesta de la base de conocimiento local (sin IA). Se usa en el plan
/// Free, en modo demo o cuando la IA no está disponible.
AssistantReply localReply(
  String question,
  List<Product> products, {
  List<ChatTurn> history = const [],
  DateTime? now,
}) {
  final today = now ?? DateTime.now();
  final q = _clean(question);
  final asked = {
    for (final h in history)
      if (h.fromUser) _clean(h.text),
  }..add(q);

  // Productos mencionados por nombre o marca.
  final mentioned = products
      .where(
        (p) =>
            (p.name.isNotEmpty && q.contains(_clean(p.name))) ||
            (p.brand.isNotEmpty &&
                _clean(p.brand).length > 2 &&
                q.contains(_clean(p.brand))),
      )
      .take(3)
      .toList();

  final scored = [
    for (final (i, t) in kbTopics.indexed) (topicScore(question, t), i, t),
  ]..sort((a, b) => a.$1 != b.$1 ? b.$1.compareTo(a.$1) : a.$2.compareTo(b.$2));
  final best = scored.first.$1;
  final topics = <KbTopic>[
    if (best > 0) scored[0].$3,
    if (best > 0 && scored[1].$1 == best) scored[1].$3,
  ].where((t) => !(t.dynamic && mentioned.isNotEmpty)).toList();

  if (mentioned.isEmpty && topics.isEmpty) {
    if (_thanks.any((w) => q == w || q.startsWith('$w '))) {
      return AssistantReply(
        kbThanks,
        suggestions: starterQuestions.take(3).toList(),
      );
    }
    if (_greetings.any((w) => q == w || q.startsWith('$w '))) {
      return AssistantReply(
        kbGreeting,
        suggestions: starterQuestions.take(4).toList(),
      );
    }
    // No repetir: cada intento fallido usa otra redacción y otros temas.
    final misses = history
        .where((h) => !h.fromUser && kbFallbacks.contains(h.text))
        .length;
    final starters = starterQuestions;
    final offset = (misses * 3) % starters.length;
    return AssistantReply(
      kbFallbacks[misses % kbFallbacks.length],
      suggestions: [
        for (var i = 0; i < 4; i++) starters[(offset + i) % starters.length],
      ],
    );
  }

  final b = StringBuffer();
  for (final p in mentioned) {
    b.writeln(_productLine(p, today));
  }
  for (final t in topics) {
    if (b.isNotEmpty) b.writeln();
    b.writeln(t.title);
    b.writeln(t.dynamic ? _dueList(products, today) : t.body);
  }
  if (topics.any((t) => t.legal)) {
    b.writeln();
    b.write(kbDisclaimer);
  }
  final used = topics.isEmpty
      ? [kbTopics.firstWhere((t) => t.id == 'vencen')]
      : topics;
  return AssistantReply(
    b.toString().trim(),
    suggestions: _followUps(used, asked),
  );
}
