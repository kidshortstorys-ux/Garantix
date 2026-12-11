import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:printing/printing.dart';

import '../../app/app_state.dart';
import '../../app/theme.dart';
import '../../data/backend.dart';
import '../../domain/consumer_rights.dart';
import '../../domain/models.dart';
import '../../domain/warranty_logic.dart';
import '../../services/claim_pdf.dart';
import '../format.dart';
import '../widgets/common.dart';

/// 12. Centro de reclamaciones: listado, seguimiento y derechos (LFPC).
class ClaimsScreen extends StatelessWidget {
  const ClaimsScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Reclamaciones')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/claims/new'),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Nueva'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 96),
        children: [
          if (s.claims.isEmpty)
            const EmptyState(
              icon: Icons.gavel_rounded,
              title: 'Sin reclamaciones',
              body: 'Cuando un producto falle, genera aquí tu solicitud con todos los datos de compra.',
            )
          else
            for (final c in s.claims) _ClaimCard(claim: c),
          const SectionHeader('Tus derechos como consumidor'),
          for (final a in consumerRights)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ExpansionTile(
                shape: const Border(),
                title: Text(
                  a.title,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                children: [Text(a.body)],
              ),
            ),
          const Padding(
            padding: EdgeInsets.all(8),
            child: Text(
              'Información general, no asesoría legal. Fuente: Ley Federal de Protección al Consumidor ($lfpcSourceUrl).',
              style: TextStyle(fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}

class _ClaimCard extends StatelessWidget {
  const _ClaimCard({required this.claim});
  final Claim claim;
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final p = s.productById(claim.productId);
    final steps = [
      ClaimStatus.draft,
      ClaimStatus.submitted,
      ClaimStatus.inReview,
      ClaimStatus.resolved,
    ];
    final idx = claim.status == ClaimStatus.rejected
        ? 3
        : steps.indexOf(claim.status);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push('/claims/${claim.id}'),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      p?.name ?? 'Producto eliminado',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                      ),
                    ),
                  ),
                  Chip(label: Text(claim.status.label)),
                ],
              ),
              Text(
                '${claim.remedy.label} · ${dateShort.format(claim.createdAt)}',
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  for (var i = 0; i < steps.length; i++)
                    Expanded(
                      child: Container(
                        height: 6,
                        margin: const EdgeInsets.only(right: 4),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(3),
                          color: i <= idx
                              ? (claim.status == ClaimStatus.rejected
                                    ? GxColors.danger
                                    : GxColors.electric)
                              : GxColors.electric.withValues(alpha: .15),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              for (final e in claim.history.reversed.take(3))
                Text(
                  '• ${dateShort.format(e.at)} — ${e.status.label}: ${e.note}',
                  style: const TextStyle(fontSize: 12.5),
                ),
              if (claim.recoveredAmount != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    'Recuperado: ${money.format(claim.recoveredAmount)}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: GxColors.ok,
                    ),
                  ),
                ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => context.push('/claims/${claim.id}'),
                  child: const Text('Ver expediente'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Generación de la solicitud de reclamación.
class NewClaimScreen extends StatefulWidget {
  const NewClaimScreen({super.key, this.productId});
  final String? productId;
  @override
  State<NewClaimScreen> createState() => _NewClaimScreenState();
}

class _NewClaimScreenState extends State<NewClaimScreen> {
  late String? _pid = widget.productId;
  ClaimRemedy _remedy = ClaimRemedy.repair;
  final _problem = TextEditingController();
  String? _letter;
  bool _busy = false;

  Future<void> _generate() async {
    final s = AppScope.read(context);
    final p = s.productById(_pid ?? '');
    if (p == null || _problem.text.trim().length < 10) {
      showSnack(
        context,
        'Elige el producto y describe el problema (mín. 10 caracteres).',
      );
      return;
    }
    setState(() => _busy = true);
    try {
      _letter = s.plan.isPremium && s.ai.isConfigured
          ? await s.ai.draftClaim(p.id, _problem.text.trim(), _remedy)
          : claimLetter(
              product: p,
              customerName: s.user?.displayName ?? '',
              problem: _problem.text.trim(),
              remedy: _remedy,
            );
    } on AiUnavailable {
      _letter = claimLetter(
        product: p,
        customerName: s.user?.displayName ?? '',
        problem: _problem.text.trim(),
        remedy: _remedy,
      );
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _save() async {
    final s = AppScope.read(context);
    final now = DateTime.now();
    await s.saveClaim(
      Claim(
        id: '',
        productId: _pid!,
        description: _problem.text.trim(),
        remedy: _remedy,
        status: ClaimStatus.draft,
        createdAt: now,
        history: [ClaimEvent(now, ClaimStatus.draft, 'Solicitud generada')],
        letter: _letter,
      ),
    );
    if (mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final eligible = s.products
        .where((p) => statusOf(p) != WarrantyStatus.expired)
        .toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Nueva reclamación')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          DropdownButtonFormField<String>(
            isExpanded: true,
            initialValue: eligible.any((p) => p.id == _pid) ? _pid : null,
            decoration: const InputDecoration(labelText: 'Producto'),
            items: [
              for (final p in eligible)
                DropdownMenuItem(value: p.id, child: Text(p.name)),
            ],
            onChanged: (v) => setState(() => _pid = v),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _problem,
            maxLines: 4,
            decoration: const InputDecoration(
              labelText: 'Describe la falla',
              hintText: 'Qué ocurre, desde cuándo y en qué condiciones de uso',
            ),
          ),
          const SizedBox(height: 12),
          SegmentedButton<ClaimRemedy>(
            segments: [
              for (final r in ClaimRemedy.values)
                ButtonSegment(value: r, label: Text(r.label.split(' ').first)),
            ],
            selected: {_remedy},
            onSelectionChanged: (v) => setState(() => _remedy = v.first),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _busy ? null : _generate,
            icon: const Icon(Icons.description_rounded),
            label: const Text('Generar solicitud'),
          ),
          if (_letter != null) ...[
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: SelectableText(_letter!),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: _letter!));
                      showSnack(context, 'Copiada al portapapeles');
                    },
                    icon: const Icon(Icons.copy_rounded),
                    label: const Text('Copiar'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    onPressed: _save,
                    child: const Text('Guardar y seguir'),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Expediente de una reclamación: bitácora, respuestas del comercio,
/// evidencia, resultado y exportación a PDF.
class ClaimDetailScreen extends StatefulWidget {
  const ClaimDetailScreen({super.key, required this.id});
  final String id;
  @override
  State<ClaimDetailScreen> createState() => _ClaimDetailScreenState();
}

class _ClaimDetailScreenState extends State<ClaimDetailScreen> {
  bool _busy = false;

  Future<void> _run(Future<void> Function() f) async {
    setState(() => _busy = true);
    try {
      await f();
    } catch (e) {
      if (mounted) showSnack(context, '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<String?> _askText(String title, String hint) async {
    final c = TextEditingController();
    final r = await showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: c,
          maxLines: 4,
          autofocus: true,
          decoration: InputDecoration(hintText: hint),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(d, c.text.trim()),
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    return (r == null || r.isEmpty) ? null : r;
  }

  Future<void> _close(Claim c, bool accepted) async {
    final note = TextEditingController();
    final amount = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(
          accepted ? 'Reclamación aceptada' : 'Reclamación rechazada',
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: note,
              decoration: InputDecoration(
                labelText: accepted
                    ? '¿Qué te dieron? (reparación, cambio, reembolso…)'
                    : '¿Qué motivo te dieron?',
              ),
            ),
            if (accepted) ...[
              const SizedBox(height: 12),
              TextField(
                controller: amount,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Dinero recuperado (opcional)',
                  prefixText: r'$ ',
                  helperText: 'Reembolso o valor de lo que te repusieron.',
                ),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(d, true),
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final s = AppScope.read(context);
    final value = double.tryParse(amount.text.replaceAll(',', '').trim());
    final status = accepted ? ClaimStatus.resolved : ClaimStatus.rejected;
    await _run(
      () => s.saveClaim(
        c
            .withStatus(
              status,
              note.text.trim().isEmpty ? status.label : note.text.trim(),
            )
            .copyWith(
              recoveredAmount: value != null && value >= 0 ? value : null,
            ),
      ),
    );
  }

  Future<void> _addEvidence(Claim c, ImageSource src) async {
    final s = AppScope.read(context);
    final f = await ImagePicker().pickImage(
      source: src,
      maxWidth: 2200,
      imageQuality: 85,
    );
    if (f == null) return;
    await _run(() async {
      final path = await s.data.uploadReceipt(
        s.user!.uid,
        await f.readAsBytes(),
        'image/jpeg',
      );
      await s.saveClaim(c.copyWith(evidencePaths: [...c.evidencePaths, path]));
      if (mounted) showSnack(context, 'Evidencia guardada de forma privada');
    });
  }

  Future<void> _pdf(Claim c, Product? p) => _run(() async {
    final s = AppScope.read(context);
    final bytes = await buildClaimPdf(
      claim: c,
      product: p,
      customerName: s.user?.displayName ?? '',
    );
    await Printing.sharePdf(
      bytes: bytes,
      filename:
          'reclamacion-${(p?.name ?? 'garantix').replaceAll(RegExp(r'[^A-Za-z0-9]+'), '-')}.pdf',
    );
  });

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    Claim? c;
    for (final x in s.claims) {
      if (x.id == widget.id) c = x;
    }
    if (c == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const EmptyState(
          icon: Icons.gavel_rounded,
          title: 'Reclamación no encontrada',
          body: 'Pudo haber sido eliminada.',
        ),
      );
    }
    final claim = c;
    final p = s.productById(claim.productId);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Expediente'),
        actions: [
          IconButton(
            tooltip: 'Descargar PDF',
            onPressed: _busy ? null : () => _pdf(claim, p),
            icon: const Icon(Icons.picture_as_pdf_rounded),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
        children: [
          if (_busy) const LinearProgressIndicator(),
          Text(
            p?.name ?? 'Producto eliminado',
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 8,
            children: [
              Chip(label: Text(claim.status.label)),
              Chip(label: Text(claim.remedy.label)),
            ],
          ),
          Text('Iniciada el ${dateLong.format(claim.createdAt)}'),
          const SizedBox(height: 8),
          Text(claim.description),
          if (claim.recoveredAmount != null) ...[
            const SizedBox(height: 12),
            Card(
              color: GxColors.ok.withValues(alpha: .12),
              child: ListTile(
                leading: const Icon(Icons.savings_rounded, color: GxColors.ok),
                title: Text(
                  'Recuperaste ${money.format(claim.recoveredAmount)}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: const Text('Dato que tú confirmaste.'),
              ),
            ),
          ],
          if (!claim.isClosed) ...[
            const SectionHeader('¿Cómo va?'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (claim.status == ClaimStatus.draft)
                  OutlinedButton(
                    onPressed: _busy
                        ? null
                        : () => _run(
                            () => s.saveClaim(
                              claim.withStatus(
                                ClaimStatus.submitted,
                                'Entregada al comercio o fabricante',
                              ),
                            ),
                          ),
                    child: const Text('Ya la entregué'),
                  ),
                if (claim.status == ClaimStatus.submitted)
                  OutlinedButton(
                    onPressed: _busy
                        ? null
                        : () => _run(
                            () => s.saveClaim(
                              claim.withStatus(
                                ClaimStatus.inReview,
                                'El comercio la está revisando',
                              ),
                            ),
                          ),
                    child: const Text('Está en revisión'),
                  ),
                FilledButton.tonal(
                  onPressed: _busy ? null : () => _close(claim, true),
                  child: const Text('Me la aceptaron'),
                ),
                OutlinedButton(
                  onPressed: _busy ? null : () => _close(claim, false),
                  child: const Text('Me la rechazaron'),
                ),
              ],
            ),
          ],
          const SectionHeader('Bitácora'),
          Card(
            child: Column(
              children: [
                for (final e in claim.history.reversed)
                  ListTile(
                    dense: true,
                    leading: Icon(
                      e.fromMerchant
                          ? Icons.storefront_rounded
                          : Icons.flag_rounded,
                      color: e.fromMerchant ? GxColors.violet : null,
                    ),
                    title: Text(
                      e.fromMerchant
                          ? 'Respuesta del comercio'
                          : e.status.label,
                    ),
                    subtitle: Text('${dateShort.format(e.at)} · ${e.note}'),
                  ),
              ],
            ),
          ),
          TextButton.icon(
            onPressed: _busy
                ? null
                : () async {
                    final t = await _askText(
                      'Respuesta del comercio',
                      'Qué te dijeron, quién y por qué medio (teléfono, correo, en tienda)…',
                    );
                    if (t != null) {
                      await _run(
                        () => s.saveClaim(claim.withMerchantResponse(t)),
                      );
                    }
                  },
            icon: const Icon(Icons.add_comment_rounded),
            label: const Text('Anotar respuesta del comercio'),
          ),
          const SectionHeader('Evidencia'),
          Card(
            child: ListTile(
              leading: const Icon(Icons.lock_rounded),
              title: Text(
                claim.evidencePaths.isEmpty
                    ? 'Sin fotos de la falla'
                    : '${claim.evidencePaths.length} archivo(s) guardado(s)',
              ),
              subtitle: const Text(
                'Fotos de la falla, del número de serie o del folio de servicio. Solo tú puedes verlas.',
              ),
            ),
          ),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _busy
                      ? null
                      : () => _addEvidence(claim, ImageSource.camera),
                  icon: const Icon(Icons.photo_camera_rounded),
                  label: const Text('Tomar foto'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _busy
                      ? null
                      : () => _addEvidence(claim, ImageSource.gallery),
                  icon: const Icon(Icons.photo_library_rounded),
                  label: const Text('De la galería'),
                ),
              ),
            ],
          ),
          if (claim.letter != null) ...[
            const SectionHeader('Texto de la solicitud'),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: SelectableText(claim.letter!),
              ),
            ),
            TextButton.icon(
              onPressed: () {
                Clipboard.setData(ClipboardData(text: claim.letter!));
                showSnack(context, 'Copiada al portapapeles');
              },
              icon: const Icon(Icons.copy_rounded),
              label: const Text('Copiar'),
            ),
          ],
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _busy ? null : () => _pdf(claim, p),
            icon: const Icon(Icons.picture_as_pdf_rounded),
            label: const Text('Descargar expediente en PDF'),
          ),
          const SizedBox(height: 8),
          const Text(
            'El PDF incluye tus datos de compra, la bitácora y un aviso: no es asesoría legal.',
            style: TextStyle(fontSize: 12),
          ),
        ],
      ),
    );
  }
}
