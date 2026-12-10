import 'dart:math' as math;

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../app/theme.dart';
import '../../domain/models.dart';
import '../../domain/warranty_logic.dart';
import '../format.dart';

/// Logotipo: escudo con trazo de verificación que forma una "G" abierta.
class GxLogo extends StatelessWidget {
  const GxLogo({
    super.key,
    this.size = 40,
    this.showWord = false,
    this.light = false,
  });
  final double size;
  final bool showWord;
  final bool light;

  @override
  Widget build(BuildContext context) {
    final mark = SizedBox.square(
      dimension: size,
      child: CustomPaint(painter: _ShieldPainter()),
    );
    if (!showWord) return mark;
    final color = light
        ? Colors.white
        : Theme.of(context).textTheme.bodyLarge!.color;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        mark,
        SizedBox(width: size * .28),
        Text(
          'GARANTIX',
          style: TextStyle(
            fontSize: size * .52,
            fontWeight: FontWeight.w800,
            letterSpacing: size * .06,
            color: color,
          ),
        ),
      ],
    );
  }
}

class _ShieldPainter extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    final w = s.width, h = s.height;
    final shield = Path()
      ..moveTo(w * .5, 0)
      ..cubicTo(w * .68, h * .1, w * .86, h * .12, w * .95, h * .13)
      ..cubicTo(w * .95, h * .55, w * .8, h * .82, w * .5, h)
      ..cubicTo(w * .2, h * .82, w * .05, h * .55, w * .05, h * .13)
      ..cubicTo(w * .14, h * .12, w * .32, h * .1, w * .5, 0)
      ..close();
    c.drawPath(
      shield,
      Paint()..shader = GxColors.brandGradient.createShader(Offset.zero & s),
    );
    c.drawPath(
      shield,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * .03
        ..color = Colors.white.withValues(alpha: .25),
    );
    final g = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * .09
      ..strokeCap = StrokeCap.round
      ..color = Colors.white;
    final r = Rect.fromCircle(center: Offset(w * .5, h * .47), radius: w * .22);
    c.drawArc(r, -math.pi * .15, -math.pi * 1.55, false, g);
    final check = Path()
      ..moveTo(w * .42, h * .5)
      ..lineTo(w * .5, h * .58)
      ..lineTo(w * .7, h * .38);
    c.drawPath(check, g);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Tarjeta tipo cartera digital para un producto.
class WalletCard extends StatelessWidget {
  const WalletCard({
    super.key,
    required this.product,
    this.index = 0,
    this.onTap,
  });
  final Product product;
  final int index;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors =
        GxColors.cardGradients[index % GxColors.cardGradients.length];
    final st = statusOf(product);
    return Semantics(
      button: onTap != null,
      label: '${product.name}, ${daysLabel(product)}',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(24),
          child: Ink(
            height: 190,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              gradient: LinearGradient(
                colors: colors,
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              boxShadow: [
                BoxShadow(
                  color: colors.last.withValues(alpha: .35),
                  blurRadius: 24,
                  offset: const Offset(0, 12),
                ),
              ],
            ),
            padding: const EdgeInsets.all(20),
            child: DefaultTextStyle(
              style: const TextStyle(color: Colors.white),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        categoryIcon(product.category),
                        color: Colors.white70,
                        size: 22,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          product.brand.toUpperCase(),
                          style: const TextStyle(
                            letterSpacing: 1.5,
                            fontSize: 12,
                            color: Colors.white70,
                          ),
                        ),
                      ),
                      StatusPill(status: st, onDark: true),
                    ],
                  ),
                  const Spacer(),
                  Text(
                    product.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${product.store} · ${dateShort.format(product.purchaseDate)}',
                    style: const TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                  const SizedBox(height: 14),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: 1 - consumedFraction(product),
                      minHeight: 6,
                      backgroundColor: Colors.white24,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          daysLabel(product),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 13),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        money.format(product.price),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class StatusPill extends StatelessWidget {
  const StatusPill({super.key, required this.status, this.onDark = false});
  final WarrantyStatus status;
  final bool onDark;
  @override
  Widget build(BuildContext context) {
    final c = statusColor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: onDark
            ? Colors.white.withValues(alpha: .18)
            : c.withValues(alpha: .14),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: c, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            statusLabel(status),
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: onDark ? Colors.white : c,
            ),
          ),
        ],
      ),
    );
  }
}

/// Fila compacta de producto para listas.
class ProductTile extends StatelessWidget {
  const ProductTile({super.key, required this.product});
  final Product product;
  @override
  Widget build(BuildContext context) {
    final st = statusOf(product);
    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        onTap: () => context.push('/product/${product.id}'),
        leading: Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            gradient: GxColors.brandGradient,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(categoryIcon(product.category), color: Colors.white),
        ),
        title: Text(
          product.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          '${product.brand} · ${daysLabel(product)}',
          style: TextStyle(color: statusColor(st)),
        ),
        trailing: Text(
          money.format(product.price),
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}

class StatTile extends StatelessWidget {
  const StatTile({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    this.onTap,
  });
  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Card(
    child: InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(height: 10),
            Text(
              value,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
            ),
            Text(label, style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ),
    ),
  );
}

class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.action, this.onAction});
  final String title;
  final String? action;
  final VoidCallback? onAction;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 20, 4, 10),
    child: Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
        ),
        if (action != null)
          TextButton(onPressed: onAction, child: Text(action!)),
      ],
    ),
  );
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
    this.action,
  });
  final IconData icon;
  final String title;
  final String body;
  final Widget? action;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
    child: Column(
      children: [
        Container(
          width: 72,
          height: 72,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: GxColors.electric.withValues(alpha: .12),
          ),
          child: Icon(icon, color: GxColors.electric, size: 34),
        ),
        const SizedBox(height: 16),
        Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        Text(
          body,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        if (action != null) ...[const SizedBox(height: 18), action!],
      ],
    ),
  );
}

/// Aviso visible cuando la app corre sin backend (modo demo).
class DemoBanner extends StatelessWidget {
  const DemoBanner({super.key});
  @override
  Widget build(BuildContext context) {
    if (!AppScope.of(context).isDemo) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: GxColors.warn.withValues(alpha: .14),
        borderRadius: BorderRadius.circular(14),
      ),
      child: const Row(
        children: [
          Icon(Icons.science_outlined, size: 18, color: GxColors.warn),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              'Modo demo local: datos de ejemplo en memoria. IA, nube y pagos requieren configuración.',
              style: TextStyle(fontSize: 12.5),
            ),
          ),
        ],
      ),
    );
  }
}

void showSnack(BuildContext context, String msg) =>
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating),
    );
