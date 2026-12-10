/// Contenido informativo sobre derechos del consumidor en México.
/// Fuente: Ley Federal de Protección al Consumidor (LFPC), texto vigente en
/// https://www.diputados.gob.mx/LeyesBiblio/pdf/LFPC.pdf — revisar ante
/// cada reforma. No constituye asesoría legal.
library;

import 'package:intl/intl.dart';

import 'models.dart';
import 'warranty_logic.dart';

class RightsArticle {
  const RightsArticle(this.title, this.body, this.keywords);
  final String title;
  final String body;
  final List<String> keywords;
}

const lfpcSourceUrl = 'https://www.diputados.gob.mx/LeyesBiblio/pdf/LFPC.pdf';
const profecoPhone = '55 5568 8722 (CDMX) · 800 468 8722 (resto del país)';

const consumerRights = <RightsArticle>[
  RightsArticle(
    'Plazo mínimo de garantía',
    'La LFPC (art. 77) establece que la garantía no puede ser inferior a 90 '
        'días contados a partir de la entrega del bien. Si el comercio o '
        'fabricante ofrece un plazo mayor, aplica el plazo ofrecido.',
    ['minimo', 'plazo', '90', 'dias', 'cuanto dura', 'duracion'],
  ),
  RightsArticle(
    'La garantía debe constar por escrito',
    'Las garantías deben expresarse claramente, en español, indicando alcance, '
        'duración, condiciones y dónde hacerla efectiva. Conserva tu póliza y '
        'tu comprobante: Garantix los guarda cifrados por ti.',
    ['poliza', 'escrito', 'ticket', 'factura', 'comprobante', 'perdi'],
  ),
  RightsArticle(
    'Reparación, reposición o devolución',
    'Si el producto presenta defectos de fabricación o no cumple con lo '
        'ofrecido, puedes solicitar su reparación, la reposición del producto '
        'o la devolución de lo pagado, según el caso (LFPC art. 92).',
    [
      'reparar',
      'reparacion',
      'cambio',
      'reposicion',
      'devolucion',
      'reembolso',
      'defecto',
      'falla',
      'no funciona',
    ],
  ),
  RightsArticle(
    'Bonificación',
    'Cuando procede la reparación, reposición o devolución, además tienes '
        'derecho a una bonificación que no puede ser menor al 20% del precio '
        'pagado (LFPC art. 92 Ter).',
    ['bonificacion', 'compensacion', '20', 'porcentaje'],
  ),
  RightsArticle(
    'Si el comercio se niega',
    'Puedes presentar una queja ante la Procuraduría Federal del Consumidor '
        '(Profeco), en línea o por el Teléfono del Consumidor: $profecoPhone. '
        'Lleva tu comprobante, la póliza y la evidencia del problema.',
    ['profeco', 'queja', 'niega', 'denuncia', 'no quieren', 'rechaz'],
  ),
];

/// Respuesta de la base de conocimiento local (sin IA). Se usa en modo demo
/// o cuando el asistente de IA no está disponible. Nunca inventa plazos:
/// solo cita la ley o los datos registrados por el usuario.
String localAnswer(String question, List<Product> products) {
  final q = normalize(question);
  final buf = StringBuffer();

  final mentioned = products.where(
    (p) =>
        q.contains(normalize(p.name)) ||
        (p.brand.isNotEmpty && q.contains(normalize(p.brand))),
  );
  for (final p in mentioned.take(2)) {
    final d = daysLeft(p);
    if (d == null) {
      buf.writeln(
        '• ${p.name}: no tengo una duración de garantía verificable. '
        'Revisa tu póliza o el comprobante y confírmala en el detalle del producto.',
      );
    } else if (d < 0) {
      buf.writeln(
        '• ${p.name}: la garantía registrada venció hace ${-d} días '
        '(${p.warranty.source.label}).',
      );
    } else {
      buf.writeln(
        '• ${p.name}: quedan $d días de garantía, vence el '
        '${DateFormat('d MMM y', 'es').format(expiryDate(p)!)} '
        '(${p.warranty.source.label}).',
      );
    }
  }

  final hits = consumerRights
      .where((a) => a.keywords.any((k) => q.contains(k)))
      .toList();
  for (final a in hits.take(2)) {
    buf.writeln('\n${a.title}\n${a.body}');
  }

  if (buf.isEmpty) {
    return 'Puedo ayudarte con plazos de garantía, qué hacer si tu producto '
        'falla, bonificaciones y cómo acudir a Profeco. También puedo decirte '
        'cuántos días le quedan a la garantía de un producto si mencionas su nombre.';
  }
  buf.writeln('\nInformación general, no asesoría legal. Fuente: LFPC.');
  return buf.toString().trim();
}

/// Plantilla de solicitud de reclamación (determinista, sin IA).
String claimLetter({
  required Product product,
  required String customerName,
  required String problem,
  required ClaimRemedy remedy,
  DateTime? today,
}) {
  final df = DateFormat("d 'de' MMMM 'de' y", 'es');
  final money = NumberFormat.currency(locale: 'es_MX', symbol: r'$');
  final exp = expiryDate(product);
  return '''
${df.format(today ?? DateTime.now())}

A quien corresponda — ${product.store.isEmpty ? product.brand : product.store}

Asunto: Solicitud de ${remedy.label.toLowerCase()} al amparo de la garantía

Por medio de la presente, yo, $customerName, solicito hacer efectiva la garantía del siguiente producto:

• Producto: ${product.name}${product.model != null ? ' (modelo ${product.model})' : ''}
• Marca: ${product.brand}
• Fecha de compra: ${df.format(product.purchaseDate)}
• Precio pagado: ${money.format(product.price)} ${product.currency}
• Establecimiento: ${product.store}
${exp != null ? '• Vigencia de la garantía: hasta el ${df.format(exp)} (${product.warranty.source.label.toLowerCase()})' : '• Vigencia de la garantía: según póliza adjunta'}

Descripción del problema:
$problem

Con fundamento en los artículos 77, 92 y 92 Ter de la Ley Federal de Protección al Consumidor, solicito la ${remedy.label.toLowerCase()} del producto y, en su caso, la bonificación correspondiente.

Adjunto copia del comprobante de compra y de la póliza de garantía.

Quedo atento(a) a su respuesta.

$customerName
'''
      .trim();
}
