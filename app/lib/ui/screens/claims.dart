import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../app/theme.dart';
import '../../data/backend.dart';
import '../../domain/consumer_rights.dart';
import '../../domain/models.dart';
import '../../domain/warranty_logic.dart';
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
            if (claim.status != ClaimStatus.resolved &&
                claim.status != ClaimStatus.rejected)
              Align(
                alignment: Alignment.centerRight,
                child: PopupMenuButton<ClaimStatus>(
                  tooltip: 'Actualizar estado',
                  onSelected: (st) => s.saveClaim(
                    claim.withStatus(st, 'Actualizado por el usuario'),
                  ),
                  itemBuilder: (_) => [
                    for (final st in ClaimStatus.values.where(
                      (x) => x != claim.status,
                    ))
                      PopupMenuItem(value: st, child: Text(st.label)),
                  ],
                  child: const Padding(
                    padding: EdgeInsets.all(8),
                    child: Text('Actualizar estado'),
                  ),
                ),
              ),
          ],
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
