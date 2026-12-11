import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../app/theme.dart';
import '../format.dart';
import '../widgets/common.dart';

/// Mi dinero: separa lo CONFIRMADO (lo que recuperaste) de lo POTENCIAL
/// (valor que sigue cubierto por garantía) y muestra el gasto por categoría.
class FinanceScreen extends StatelessWidget {
  const FinanceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final f = s.finance;
    final maxCat = f.byCategory.values.fold<double>(0, (a, b) => a > b ? a : b);
    return Scaffold(
      appBar: AppBar(title: const Text('Mi dinero')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Card(
            color: GxColors.ok.withValues(alpha: .12),
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Dinero recuperado (confirmado)'),
                  const SizedBox(height: 4),
                  Text(
                    money.format(f.recoveredConfirmed),
                    style: const TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.w800,
                      color: GxColors.ok,
                    ),
                  ),
                  Text(
                    f.resolvedClaims == 0
                        ? 'Aún no tienes reclamaciones aceptadas.'
                        : 'De ${f.resolvedClaims} reclamación(es) aceptada(s). Solo cuenta lo que tú anotaste.',
                    style: const TextStyle(fontSize: 13),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: StatTile(
                  label: 'Cubierto por garantía',
                  value: money.format(f.coveredValue),
                  icon: Icons.shield_rounded,
                  color: GxColors.electric,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: StatTile(
                  label: 'En reclamación',
                  value: money.format(f.inClaimValue),
                  icon: Icons.gavel_rounded,
                  color: GxColors.warn,
                ),
              ),
            ],
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Text(
              '“Cubierto por garantía” es lo que pagaste por productos con garantía vigente. '
              'No es un ahorro: es dinero que podrías recuperar si algo falla y reclamas a tiempo.',
              style: TextStyle(fontSize: 12.5),
            ),
          ),
          SectionHeader('Gasto por categoría · ${money.format(f.totalSpent)}'),
          if (f.byCategory.isEmpty)
            const Text('Registra productos para ver en qué gastas.')
          else
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    for (final e in f.byCategory.entries)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(categoryIcon(e.key), size: 18),
                                const SizedBox(width: 8),
                                Expanded(child: Text(e.key.label)),
                                Text(
                                  money.format(e.value),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: LinearProgressIndicator(
                                value: maxCat == 0 ? 0 : e.value / maxCat,
                                minHeight: 8,
                                color: GxColors.violet,
                                backgroundColor: GxColors.violet.withValues(
                                  alpha: .12,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
