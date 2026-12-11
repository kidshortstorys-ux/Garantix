import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../app/theme.dart';
import '../../data/backend.dart';
import '../../domain/models.dart';
import '../format.dart';
import '../widgets/common.dart';

/// 5. Escáner inteligente.
/// Flujo: foto → comprobante cifrado en Storage → (Premium) IA en Cloud
/// Functions extrae campos con nivel de confianza → el usuario revisa y
/// confirma. La garantía solo se precarga si está impresa en el comprobante.
class ScannerScreen extends StatefulWidget {
  const ScannerScreen({super.key});
  @override
  State<ScannerScreen> createState() => _ScannerScreenState();
}

class _ScannerScreenState extends State<ScannerScreen>
    with SingleTickerProviderStateMixin {
  late final _anim = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 2),
  )..repeat(reverse: true);
  String? _stage;
  ScanResult? _result;
  String? _path;
  String? _error;

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  Future<void> _pick(ImageSource src) async {
    final s = AppScope.read(context);
    setState(() {
      _error = null;
      _result = null;
    });
    try {
      final f = await ImagePicker().pickImage(
        source: src,
        maxWidth: 2200,
        imageQuality: 85,
      );
      if (f == null) return;
      setState(() => _stage = 'Guardando comprobante de forma segura…');
      final bytes = await f.readAsBytes();
      _path = await s.data.uploadReceipt(s.user!.uid, bytes, 'image/jpeg');
      if (!s.plan.isPremium || !s.ai.isConfigured) {
        setState(() => _stage = null);
        if (!mounted) return;
        showSnack(
          context,
          s.ai.isConfigured
              ? 'Comprobante guardado. El escaneo con IA es parte de Premium; captura los datos.'
              : 'Comprobante guardado. IA no configurada: captura los datos manualmente.',
        );
        _openForm(null);
        return;
      }
      setState(() => _stage = 'Analizando con IA…');
      final r = await s.ai.scanReceipt(_path!);
      setState(() {
        _result = r;
        _stage = null;
      });
    } on AiUnavailable catch (e) {
      setState(() {
        _error = e.message;
        _stage = null;
      });
    } catch (e) {
      setState(() {
        _error = 'No se pudo procesar la imagen: $e';
        _stage = null;
      });
    }
  }

  void _openForm(ScanResult? r) {
    final p = Product(
      id: '',
      name: r?.productName.value ?? '',
      brand: r?.brand.value ?? '',
      model: r?.model.value,
      category: r?.category ?? ProductCategory.other,
      price: r?.price.value ?? 0,
      store: r?.store.value ?? '',
      purchaseDate: r?.purchaseDate.value ?? DateTime.now(),
      warranty: WarrantyInfo(
        months: r?.warrantyMonths,
        source: r?.warrantyMonths != null
            ? WarrantySource.receipt
            : WarrantySource.unknown,
        evidenceNote: r?.warrantyEvidence,
      ),
      receiptPaths: [?_path],
      returnPolicy: r?.returnDays != null
          ? ReturnPolicy(
              days: r!.returnDays!,
              source: WarrantySource.receipt,
              evidenceNote: r.returnEvidence,
            )
          : null,
    );
    context.push('/product-form', extra: p);
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final r = _result;
    return Scaffold(
      appBar: AppBar(title: const Text('Escáner inteligente')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const DemoBanner(),
          AspectRatio(
            aspectRatio: 3 / 4,
            child: Container(
              decoration: BoxDecoration(
                color: GxColors.navy,
                borderRadius: BorderRadius.circular(28),
              ),
              child: Stack(
                children: [
                  Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.receipt_long_rounded,
                          size: 72,
                          color: Colors.white24,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          _stage ?? 'Encuadra el ticket completo con buena luz',
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.white70),
                        ),
                        if (_stage != null)
                          const Padding(
                            padding: EdgeInsets.only(top: 16),
                            child: CircularProgressIndicator(
                              color: Colors.white,
                            ),
                          ),
                      ],
                    ),
                  ),
                  // Marco y línea de escaneo animada.
                  Positioned.fill(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: GxColors.electric,
                            width: 2,
                          ),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: AnimatedBuilder(
                          animation: _anim,
                          builder: (_, _) => Align(
                            alignment: Alignment(0, _anim.value * 2 - 1),
                            child: Container(
                              height: 2,
                              margin: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                              decoration: BoxDecoration(
                                boxShadow: [
                                  BoxShadow(
                                    color: GxColors.electric.withValues(
                                      alpha: .8,
                                    ),
                                    blurRadius: 12,
                                  ),
                                ],
                                color: GxColors.electric,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: _stage != null
                      ? null
                      : () => _pick(ImageSource.camera),
                  icon: const Icon(Icons.photo_camera_rounded),
                  label: const Text('Cámara'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _stage != null
                      ? null
                      : () => _pick(ImageSource.gallery),
                  icon: const Icon(Icons.photo_library_rounded),
                  label: const Text('Galería'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          TextButton(
            onPressed: () => _openForm(null),
            child: const Text('Capturar manualmente'),
          ),
          if (!s.plan.isPremium)
            Card(
              child: ListTile(
                leading: const Icon(
                  Icons.workspace_premium_rounded,
                  color: GxColors.violet,
                ),
                title: const Text('Extracción automática con IA'),
                subtitle: const Text(
                  'Disponible en Premium. En Free guardas el comprobante y capturas los datos.',
                ),
                onTap: () => context.push('/plans'),
              ),
            ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Card(
                color: GxColors.danger.withValues(alpha: .1),
                child: ListTile(
                  leading: const Icon(
                    Icons.error_outline,
                    color: GxColors.danger,
                  ),
                  title: Text(_error!),
                  trailing: TextButton(
                    onPressed: () => _openForm(null),
                    child: const Text('Manual'),
                  ),
                ),
              ),
            ),
          if (r != null) ...[
            const SectionHeader('Revisa lo que encontramos'),
            Card(
              child: Column(
                children: [
                  _field('Producto', r.productName.value, r.productName),
                  _field('Marca', r.brand.value, r.brand),
                  _field('Modelo', r.model.value, r.model),
                  _field(
                    'Precio',
                    r.price.value == null ? null : money.format(r.price.value),
                    r.price,
                  ),
                  _field('Establecimiento', r.store.value, r.store),
                  _field(
                    'Fecha',
                    r.purchaseDate.value == null
                        ? null
                        : dateShort.format(r.purchaseDate.value!),
                    r.purchaseDate,
                  ),
                  ListTile(
                    dense: true,
                    title: const Text('Garantía'),
                    subtitle: Text(
                      r.warrantyMonths != null
                          ? '${r.warrantyMonths} meses — impresa en el comprobante: “${r.warrantyEvidence ?? ''}”'
                          : 'No aparece en el comprobante. Te pediremos confirmarla.',
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () => _openForm(r),
              child: const Text('Revisar y guardar'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _field(String label, String? value, Extracted e) => ListTile(
    dense: true,
    title: Text(label),
    subtitle: Text(value ?? 'No detectado'),
    trailing: Icon(
      e.needsReview ? Icons.warning_amber_rounded : Icons.check_circle_rounded,
      color: e.needsReview ? GxColors.warn : GxColors.ok,
    ),
  );
}
