import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../app/theme.dart';
import '../../domain/models.dart';
import '../../domain/warranty_logic.dart';
import '../format.dart';
import '../widgets/common.dart';

/// 6. Mis productos (historial, buscador y categorías).
class ProductsScreen extends StatefulWidget {
  const ProductsScreen({super.key});
  @override
  State<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends State<ProductsScreen> {
  String _q = '';
  ProductCategory? _cat;
  bool _cards = true;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    var list = searchProducts(s.products, _q);
    if (_cat != null) list = list.where((p) => p.category == _cat).toList();
    final cats = s.products.map((p) => p.category).toSet().toList();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Mis productos'),
        actions: [
          IconButton(
            tooltip: _cards ? 'Ver como lista' : 'Ver como tarjetas',
            onPressed: () => setState(() => _cards = !_cards),
            icon: Icon(
              _cards ? Icons.view_list_rounded : Icons.view_carousel_rounded,
            ),
          ),
          IconButton(
            tooltip: 'Agregar manualmente',
            onPressed: () => context.push('/product-form'),
            icon: const Icon(Icons.add_rounded),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        children: [
          TextField(
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search_rounded),
              hintText: 'Buscar por producto, marca o tienda',
            ),
            onChanged: (v) => setState(() => _q = v),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: const Text('Todos'),
                    selected: _cat == null,
                    onSelected: (_) => setState(() => _cat = null),
                  ),
                ),
                for (final c in cats)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      avatar: Icon(categoryIcon(c), size: 16),
                      label: Text(c.label),
                      selected: _cat == c,
                      onSelected: (_) =>
                          setState(() => _cat = _cat == c ? null : c),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '${list.length} de ${s.products.length} · ${s.plan.isPremium ? 'ilimitados' : 'máx. $freePlanProductLimit en Free'}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          if (list.isEmpty)
            EmptyState(
              icon: Icons.search_off_rounded,
              title: s.products.isEmpty
                  ? 'Sin productos todavía'
                  : 'Sin resultados',
              body: s.products.isEmpty
                  ? 'Agrega tu primera compra.'
                  : 'Prueba con otra búsqueda.',
            )
          else
            for (var i = 0; i < list.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _cards
                    ? WalletCard(
                        product: list[i],
                        index: i,
                        onTap: () => context.push('/product/${list[i].id}'),
                      )
                    : ProductTile(product: list[i]),
              ),
        ],
      ),
    );
  }
}

/// 7. Detalle del producto y garantía.
class ProductDetailScreen extends StatelessWidget {
  const ProductDetailScreen({super.key, required this.id});
  final String id;
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final p = s.productById(id);
    if (p == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const EmptyState(
          icon: Icons.inventory_2_outlined,
          title: 'Producto no encontrado',
          body: 'Pudo haber sido eliminado.',
        ),
      );
    }
    final exp = expiryDate(p);
    final st = statusOf(p);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Detalle'),
        actions: [
          IconButton(
            tooltip: 'Editar',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => context.push('/product-form?id=${p.id}'),
          ),
          IconButton(
            tooltip: 'Eliminar',
            icon: const Icon(Icons.delete_outline_rounded),
            onPressed: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (c) => AlertDialog(
                  title: const Text('¿Eliminar producto?'),
                  content: const Text(
                    'Se borrarán sus datos y comprobantes. Esta acción no se puede deshacer.',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(c, false),
                      child: const Text('Cancelar'),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(c, true),
                      child: const Text('Eliminar'),
                    ),
                  ],
                ),
              );
              if (ok == true && context.mounted) {
                await s.deleteProduct(p.id);
                if (context.mounted) context.pop();
              }
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
        children: [
          WalletCard(product: p),
          const SizedBox(height: 20),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Row(
                children: [
                  SizedBox(
                    width: 84,
                    height: 84,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        CircularProgressIndicator(
                          value: exp == null ? 0 : 1 - consumedFraction(p),
                          strokeWidth: 8,
                          strokeCap: StrokeCap.round,
                          color: statusColor(st),
                          backgroundColor: statusColor(st)
                              .withValues(alpha: .15),
                        ),
                        Center(
                          child: Text(
                            exp == null
                                ? '?'
                                : '${(daysLeft(p)!).clamp(0, 99999)}',
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 18),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        StatusPill(status: st),
                        const SizedBox(height: 8),
                        Text(
                          daysLabel(p),
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          exp == null
                              ? 'Confirma la duración para calcular el vencimiento.'
                              : 'Vence el ${dateLong.format(exp)}',
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (!p.warranty.isVerified) ...[
            const SizedBox(height: 12),
            Card(
              color: GxColors.warn.withValues(alpha: .12),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Garantía sin información verificable',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'No encontramos el plazo en tu comprobante. Revisa la póliza del fabricante '
                      'y confirma la duración. Por ley (LFPC art. 77) la garantía no puede ser menor a 90 días.',
                    ),
                    const SizedBox(height: 10),
                    FilledButton.tonal(
                      onPressed: () => context.push('/product-form?id=${p.id}'),
                      child: const Text('Confirmar duración'),
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SectionHeader('Datos de compra'),
          Card(
            child: Column(
              children: [
                _row('Producto', p.name),
                _row('Marca', p.brand),
                if (p.model != null) _row('Modelo', p.model!),
                _row('Categoría', p.category.label),
                _row('Precio', '${money.format(p.price)} ${p.currency}'),
                _row('Establecimiento', p.store),
                _row('Fecha de compra', dateLong.format(p.purchaseDate)),
              ],
            ),
          ),
          const SectionHeader('Garantía'),
          Card(
            child: Column(
              children: [
                _row(
                  'Duración',
                  p.warranty.months == null
                      ? 'Sin confirmar'
                      : '${p.warranty.months} meses',
                ),
                _row('Origen del dato', p.warranty.source.label),
                if (p.warranty.evidenceNote != null)
                  _row('Evidencia', p.warranty.evidenceNote!),
                if (p.warranty.terms != null)
                  _row('Condiciones', p.warranty.terms!),
              ],
            ),
          ),
          const SectionHeader('Devolución en tienda'),
          Card(
            child: Builder(
              builder: (_) {
                final rd = returnDeadline(p);
                final left = returnDaysLeft(p);
                if (rd == null) {
                  return ListTile(
                    leading: const Icon(Icons.assignment_return_outlined),
                    title: const Text('Sin plazo registrado'),
                    subtitle: const Text(
                      'Si tu ticket dice cuántos días tienes para devolver o cambiar, agrégalo al editar el producto.',
                    ),
                    onTap: () => context.push('/product-form?id=${p.id}'),
                  );
                }
                final open = left! >= 0;
                return ListTile(
                  leading: Icon(
                    Icons.assignment_return_rounded,
                    color: !open
                        ? null
                        : left <= 7
                        ? GxColors.warn
                        : GxColors.ok,
                  ),
                  title: Text(
                    !open
                        ? 'Plazo de devolución terminado'
                        : left == 0
                        ? 'Hoy es el último día para devolver'
                        : 'Quedan $left ${left == 1 ? 'día' : 'días'} para devolver',
                  ),
                  subtitle: Text(
                    'Hasta el ${dateLong.format(rd)} · ${p.returnPolicy!.source.label}'
                    '${p.returnPolicy!.evidenceNote != null ? ' · “${p.returnPolicy!.evidenceNote}”' : ''}',
                  ),
                );
              },
            ),
          ),
          const SectionHeader('Comprobantes'),
          Card(
            child: ListTile(
              leading: const Icon(Icons.lock_rounded),
              title: Text(
                p.receiptPaths.isEmpty
                    ? 'Sin comprobantes adjuntos'
                    : '${p.receiptPaths.length} comprobante(s) guardado(s)',
              ),
              subtitle: const Text(
                'Almacenados de forma privada; solo tú puedes verlos.',
              ),
            ),
          ),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: st == WarrantyStatus.expired
                ? null
                : () => context.push('/claims/new?product=${p.id}'),
            icon: const Icon(Icons.gavel_rounded),
            label: Text(
              st == WarrantyStatus.expired
                  ? 'Garantía vencida'
                  : 'Iniciar reclamación',
            ),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () => context.go('/assistant'),
            icon: const Icon(Icons.auto_awesome),
            label: const Text('Preguntar al asistente'),
          ),
        ],
      ),
    );
  }

  Widget _row(String k, String v) => ListTile(
    dense: true,
    title: Text(k, style: const TextStyle(fontSize: 13)),
    trailing: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 200),
      child: Text(
        v,
        textAlign: TextAlign.right,
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
    ),
  );
}

/// 8 y 9. Garantías próximas a vencer / vencidas.
class WarrantyListScreen extends StatelessWidget {
  const WarrantyListScreen({super.key, required this.expired});
  final bool expired;
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final list = s.byStatus(
      expired ? WarrantyStatus.expired : WarrantyStatus.expiringSoon,
    );
    return Scaffold(
      appBar: AppBar(
        title: Text(expired ? 'Garantías vencidas' : 'Próximas a vencer'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            expired
                ? 'Conserva el historial: algunos fabricantes ofrecen extensiones o reparación con costo.'
                : 'Garantías que vencen en los próximos 90 días. Te avisaremos a los ${milestonesLabel(AppScope.of(context).reminderDays)} antes.',
          ),
          const SizedBox(height: 16),
          if (list.isEmpty)
            EmptyState(
              icon: expired
                  ? Icons.history_toggle_off_rounded
                  : Icons.check_circle_outline_rounded,
              title: expired ? 'Sin garantías vencidas' : 'Todo en orden',
              body: expired
                  ? 'Ninguna de tus garantías ha vencido.'
                  : 'Nada vence en los próximos 90 días.',
            )
          else
            for (final p in list)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: ProductTile(product: p),
              ),
        ],
      ),
    );
  }
}

/// Alta/edición manual (y confirmación de datos tras el escaneo).
class ProductFormScreen extends StatefulWidget {
  const ProductFormScreen({super.key, this.id, this.initial});
  final String? id;
  final Product? initial;
  @override
  State<ProductFormScreen> createState() => _ProductFormScreenState();
}

class _ProductFormScreenState extends State<ProductFormScreen> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _name,
      _brand,
      _model,
      _price,
      _store,
      _months,
      _terms,
      _returnDays;
  late ProductCategory _cat;
  late DateTime _date;
  late WarrantySource _source;
  Product? _base;
  bool _busy = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_nameInit) return;
    _nameInit = true;
    _base =
        widget.initial ??
        (widget.id != null
            ? AppScope.read(context).productById(widget.id!)
            : null);
    final b = _base;
    _name = TextEditingController(text: b?.name);
    _brand = TextEditingController(text: b?.brand);
    _model = TextEditingController(text: b?.model);
    _price = TextEditingController(
      text: b == null || b.price == 0 ? '' : b.price.toStringAsFixed(2),
    );
    _store = TextEditingController(text: b?.store);
    _months = TextEditingController(text: b?.warranty.months?.toString() ?? '');
    _terms = TextEditingController(text: b?.warranty.terms);
    _returnDays = TextEditingController(
      text: b?.returnPolicy?.days.toString() ?? '',
    );
    _cat = b?.category ?? ProductCategory.electronics;
    _date = b?.purchaseDate ?? DateTime.now();
    _source = b?.warranty.source ?? WarrantySource.unknown;
  }

  bool _nameInit = false;

  /// Conserva el origen "impreso en comprobante" si el número no cambió;
  /// si el usuario lo escribe o lo corrige, queda como confirmado por él.
  ReturnPolicy? _returnPolicy() {
    final d = int.tryParse(_returnDays.text.trim());
    if (d == null) return null;
    final prev = _base?.returnPolicy;
    if (prev != null && prev.days == d) return prev;
    return ReturnPolicy(days: d, source: WarrantySource.userConfirmed);
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final s = AppScope.read(context);
    final months = int.tryParse(_months.text.trim());
    var source = _source;
    if (months == null) source = WarrantySource.unknown;
    if (months != null && source == WarrantySource.unknown) {
      source = WarrantySource.userConfirmed;
    }
    final p = Product(
      id: widget.initial?.id ?? _base?.id ?? '',
      name: _name.text.trim(),
      brand: _brand.text.trim(),
      model: _model.text.trim().isEmpty ? null : _model.text.trim(),
      serialNumber: _base?.serialNumber,
      category: _cat,
      price: double.tryParse(_price.text.replaceAll(',', '')) ?? 0,
      store: _store.text.trim(),
      purchaseDate: _date,
      warranty: WarrantyInfo(
        months: months,
        source: source,
        terms: _terms.text.trim().isEmpty ? null : _terms.text.trim(),
        evidenceNote: _base?.warranty.evidenceNote,
      ),
      receiptPaths: _base?.receiptPaths ?? const [],
      notes: _base?.notes,
      returnPolicy: _returnPolicy(),
    );
    setState(() => _busy = true);
    try {
      final id = await s.saveProduct(p);
      if (!mounted) return;
      showSnack(context, 'Producto guardado');
      context.pushReplacement('/product/$id');
    } catch (e) {
      if (!mounted) return;
      showSnack(context, e is StateError ? e.message : '$e');
      if (e is StateError) context.push('/plans');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _base == null || _base!.id.isEmpty
              ? 'Nuevo producto'
              : 'Editar producto',
        ),
      ),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            TextFormField(
              controller: _name,
              decoration: const InputDecoration(labelText: 'Producto *'),
              validator: (v) => (v ?? '').trim().isEmpty ? 'Requerido' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _brand,
              decoration: const InputDecoration(labelText: 'Marca *'),
              validator: (v) => (v ?? '').trim().isEmpty ? 'Requerido' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _model,
              decoration: const InputDecoration(labelText: 'Modelo'),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<ProductCategory>(
              isExpanded: true,
              initialValue: _cat,
              decoration: const InputDecoration(labelText: 'Categoría'),
              items: [
                for (final c in ProductCategory.values)
                  DropdownMenuItem(value: c, child: Text(c.label)),
              ],
              onChanged: (v) => setState(() => _cat = v ?? _cat),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _price,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Precio (MXN) *',
                prefixText: r'$ ',
              ),
              validator: (v) =>
                  (double.tryParse((v ?? '').replaceAll(',', '')) ?? -1) < 0
                  ? 'Precio inválido'
                  : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _store,
              decoration: const InputDecoration(labelText: 'Establecimiento *'),
              validator: (v) => (v ?? '').trim().isEmpty ? 'Requerido' : null,
            ),
            const SizedBox(height: 12),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Fecha de compra'),
              subtitle: Text(dateLong.format(_date)),
              trailing: const Icon(Icons.calendar_month_rounded),
              onTap: () async {
                final d = await showDatePicker(
                  context: context,
                  initialDate: _date,
                  firstDate: DateTime(2000),
                  lastDate: DateTime.now(),
                );
                if (d != null) setState(() => _date = d);
              },
            ),
            const Divider(height: 32),
            const Text(
              'Garantía',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            const Text(
              'Escribe la duración SOLO si aparece en tu comprobante o póliza. '
              'Si la dejas vacía quedará “por confirmar”.',
              style: TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _months,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Duración en meses',
                suffixText: 'meses',
              ),
              validator: (v) {
                if ((v ?? '').trim().isEmpty) return null;
                final n = int.tryParse(v!.trim());
                return n == null || n < 1 || n > 600
                    ? 'Entre 1 y 600 meses'
                    : null;
              },
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<WarrantySource>(
              isExpanded: true,
              initialValue: _source,
              decoration: const InputDecoration(
                labelText: 'Origen de la información',
              ),
              items: [
                for (final w in WarrantySource.values)
                  DropdownMenuItem(value: w, child: Text(w.label)),
              ],
              onChanged: (v) => setState(() => _source = v ?? _source),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _terms,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Condiciones (opcional)',
              ),
            ),
            const Divider(height: 32),
            const Text(
              'Plazo para devolver o cambiar',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            const Text(
              'Solo si tu ticket o la tienda te lo indicó por escrito. Te avisaremos antes de que se termine.',
              style: TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _returnDays,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: 'Días para devolver (opcional)',
                suffixText: 'días',
                helperText:
                    _base?.returnPolicy?.source == WarrantySource.receipt
                    ? 'Leído de tu comprobante: “${_base?.returnPolicy?.evidenceNote ?? ''}”'
                    : null,
              ),
              validator: (v) {
                if ((v ?? '').trim().isEmpty) return null;
                final n = int.tryParse(v!.trim());
                return n == null || n < 1 || n > 365
                    ? 'Entre 1 y 365 días'
                    : null;
              },
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _busy ? null : _save,
              child: const Text('Guardar'),
            ),
          ],
        ),
      ),
    );
  }
}
