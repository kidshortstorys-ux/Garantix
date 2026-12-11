import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../domain/consumer_rights.dart';
import '../domain/models.dart';
import '../domain/warranty_logic.dart';

/// Aviso que acompaña a todo PDF generado por Garantix.
const pdfLegalDisclaimer =
    'Documento generado por Garantix con la información que capturó el usuario. '
    'No es asesoría legal ni garantiza el resultado de la reclamación. Revisa que '
    'los datos coincidan con tu comprobante antes de presentarlo. La duración de la '
    'garantía solo se muestra si está impresa en el comprobante, en la póliza del '
    'fabricante o si el usuario la confirmó. Orientación gratuita: Profeco, '
    'Teléfono del Consumidor $profecoPhone.';

/// Las fuentes estándar del PDF solo cubren Latin-1: sustituye los
/// caracteres tipográficos comunes para que nunca falle la generación.
String pdfSafe(String s) {
  const map = {
    '“': '"',
    '”': '"',
    '‘': "'",
    '’': "'",
    '—': '-',
    '–': '-',
    '…': '...',
    '•': '-',
    '·': '-',
    ' ': ' ',
  };
  final b = StringBuffer();
  for (final r in s.runes) {
    final c = String.fromCharCode(r);
    if (map.containsKey(c)) {
      b.write(map[c]);
    } else if (r < 256) {
      b.write(c);
    } else {
      b.write('?');
    }
  }
  return b.toString();
}

/// Expediente de reclamación en PDF: datos de compra, garantía, solicitud,
/// bitácora (incluye respuestas del comercio), evidencia y resultado.
Future<Uint8List> buildClaimPdf({
  required Claim claim,
  required Product? product,
  required String customerName,
  DateTime? now,
}) async {
  final date = DateFormat("d 'de' MMMM 'de' y", 'es');
  final money = NumberFormat.currency(locale: 'es_MX', symbol: r'$');
  final t = pdfSafe;
  final doc = pw.Document(title: 'Reclamación Garantix', author: 'Garantix');

  pw.Widget kv(String k, String v) => pw.Padding(
    padding: const pw.EdgeInsets.symmetric(vertical: 2),
    child: pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.SizedBox(
          width: 150,
          child: pw.Text(
            t(k),
            style: const pw.TextStyle(color: PdfColors.grey700),
          ),
        ),
        pw.Expanded(child: pw.Text(t(v))),
      ],
    ),
  );

  pw.Widget h(String s) => pw.Padding(
    padding: const pw.EdgeInsets.only(top: 14, bottom: 6),
    child: pw.Text(
      t(s),
      style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold),
    ),
  );

  final p = product;
  final exp = p == null ? null : expiryDate(p);
  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.letter,
      margin: const pw.EdgeInsets.all(40),
      footer: (c) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Divider(color: PdfColors.grey400),
          pw.Text(
            t(pdfLegalDisclaimer),
            style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey700),
          ),
          pw.Align(
            alignment: pw.Alignment.centerRight,
            child: pw.Text(
              'Página ${c.pageNumber} de ${c.pagesCount}',
              style: const pw.TextStyle(fontSize: 8),
            ),
          ),
        ],
      ),
      build: (_) => [
        pw.Text(
          'Expediente de reclamación de garantía',
          style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
        ),
        pw.Text(
          t(
            'Generado el ${date.format(now ?? DateTime.now())} · Estado: ${claim.status.label}',
          ),
          style: const pw.TextStyle(color: PdfColors.grey700),
        ),
        h('Consumidor'),
        kv('Nombre', customerName.isEmpty ? '(sin nombre)' : customerName),
        h('Producto'),
        if (p == null)
          pw.Text('El producto fue eliminado de la cuenta.')
        else ...[
          kv('Producto', p.name),
          kv('Marca', p.brand),
          if (p.model != null) kv('Modelo', p.model!),
          if (p.serialNumber != null) kv('Número de serie', p.serialNumber!),
          kv('Establecimiento', p.store),
          kv('Fecha de compra', date.format(p.purchaseDate)),
          kv('Precio pagado', '${money.format(p.price)} ${p.currency}'),
          kv('Comprobantes guardados', '${p.receiptPaths.length}'),
          h('Garantía'),
          kv(
            'Duración',
            p.warranty.months == null
                ? 'Sin confirmar (no hay información verificable)'
                : '${p.warranty.months} meses',
          ),
          kv('Origen del dato', p.warranty.source.label),
          if (p.warranty.evidenceNote != null)
            kv('Texto en el comprobante', p.warranty.evidenceNote!),
          if (exp != null) kv('Vigente hasta', date.format(exp)),
        ],
        h('Solicitud'),
        kv('Fecha de inicio', date.format(claim.createdAt)),
        kv('Lo que pide el consumidor', claim.remedy.label),
        kv('Descripción de la falla', claim.description),
        if (claim.letter != null) ...[
          h('Texto de la solicitud'),
          pw.Text(t(claim.letter!)),
        ],
        h('Bitácora'),
        ...[
          for (final e in claim.history)
            pw.Bullet(
              text: t(
                '${date.format(e.at)} - ${e.fromMerchant ? 'Respuesta del comercio' : e.status.label}: ${e.note}',
              ),
            ),
        ],
        h('Evidencia adjunta'),
        pw.Text(
          claim.evidencePaths.isEmpty
              ? 'Sin archivos adjuntos.'
              : t(
                  '${claim.evidencePaths.length} archivo(s) guardados de forma privada en la cuenta del consumidor. '
                  'Pueden mostrarse desde la app si se solicitan.',
                ),
        ),
        if (claim.isClosed) ...[
          h('Resultado'),
          kv(
            'Resultado',
            claim.status == ClaimStatus.resolved ? 'Aceptada' : 'Rechazada',
          ),
          if (claim.recoveredAmount != null)
            kv(
              'Monto recuperado (dicho por el usuario)',
              money.format(claim.recoveredAmount),
            ),
        ],
      ],
    ),
  );
  return doc.save();
}
