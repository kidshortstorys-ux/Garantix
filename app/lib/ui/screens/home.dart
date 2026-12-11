import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../app/theme.dart';
import '../../domain/models.dart';
import '../../domain/warranty_logic.dart';
import '../format.dart';
import '../widgets/common.dart';

/// Contenedor con barra inferior: Inicio | Productos | Escanear | Asistente | Perfil.
class ShellScaffold extends StatelessWidget {
  const ShellScaffold({super.key, required this.shell});
  final StatefulNavigationShell shell;
  @override
  Widget build(BuildContext context) => Scaffold(
    body: shell,
    bottomNavigationBar: NavigationBar(
      selectedIndex: shell.currentIndex,
      onDestinationSelected: (i) =>
          shell.goBranch(i, initialLocation: i == shell.currentIndex),
      destinations: const [
        NavigationDestination(
          icon: Icon(Icons.home_outlined),
          selectedIcon: Icon(Icons.home_rounded),
          label: 'Inicio',
        ),
        NavigationDestination(
          icon: Icon(Icons.wallet_outlined),
          selectedIcon: Icon(Icons.wallet_rounded),
          label: 'Productos',
        ),
        NavigationDestination(
          icon: Icon(Icons.document_scanner_outlined),
          selectedIcon: Icon(Icons.document_scanner_rounded),
          label: 'Escanear',
        ),
        NavigationDestination(
          icon: Icon(Icons.auto_awesome_outlined),
          selectedIcon: Icon(Icons.auto_awesome),
          label: 'Asistente',
        ),
        NavigationDestination(
          icon: Icon(Icons.person_outline_rounded),
          selectedIcon: Icon(Icons.person_rounded),
          label: 'Perfil',
        ),
      ],
    ),
  );
}

String _greeting() {
  final h = DateTime.now().hour;
  if (h < 12) return 'Buenos días';
  if (h < 19) return 'Buenas tardes';
  return 'Buenas noches';
}

/// 4. Panel principal.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final sum = s.summary;
    final recent = s.products.take(3).toList();
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          children: [
            Row(
              children: [
                const GxLogo(size: 34),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _greeting(),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      Text(
                        s.user?.firstName ?? '',
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Notificaciones',
                  onPressed: () => context.push('/notifications'),
                  icon: Badge(
                    isLabelVisible: s.unreadCount > 0,
                    label: Text('${s.unreadCount}'),
                    child: const Icon(Icons.notifications_none_rounded),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            const DemoBanner(),
            // Urgente: plazos de devolución que se acaban.
            for (final p in returnsClosingSoon(s.products))
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Card(
                  color: GxColors.warn.withValues(alpha: .12),
                  child: ListTile(
                    leading: const Icon(
                      Icons.assignment_return_rounded,
                      color: GxColors.warn,
                    ),
                    title: Text(
                      returnDaysLeft(p) == 0
                          ? 'Hoy es el último día para devolver'
                          : 'Quedan ${returnDaysLeft(p)} días para devolver',
                    ),
                    subtitle: Text(p.name),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.push('/product/${p.id}'),
                  ),
                ),
              ),
            // Tarjeta de valor protegido.
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                gradient: GxColors.brandGradient,
                borderRadius: BorderRadius.circular(28),
                boxShadow: [
                  BoxShadow(
                    color: GxColors.electric.withValues(alpha: .35),
                    blurRadius: 30,
                    offset: const Offset(0, 14),
                  ),
                ],
              ),
              child: DefaultTextStyle(
                style: const TextStyle(color: Colors.white),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Valor total registrado',
                      style: TextStyle(color: Colors.white70),
                    ),
                    const SizedBox(height: 6),
                    TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: sum.totalValue),
                      duration: const Duration(milliseconds: 900),
                      curve: Curves.easeOutCubic,
                      builder: (_, v, _) => Text(
                        money.format(v),
                        style: const TextStyle(
                          fontSize: 36,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${s.products.length} productos · plan ${s.plan == Plan.family
                          ? 'Familiar'
                          : s.plan.isPremium
                          ? 'Premium'
                          : 'Free'}',
                      style: const TextStyle(color: Colors.white70),
                    ),
                    const SizedBox(height: 18),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: GxColors.navy,
                        minimumSize: const Size.fromHeight(48),
                      ),
                      onPressed: () => context.go('/scan'),
                      icon: const Icon(Icons.document_scanner_rounded),
                      label: const Text('Escanear un ticket'),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: StatTile(
                    label: 'Activas',
                    value: '${sum.activeIncludingSoon}',
                    icon: Icons.verified_rounded,
                    color: GxColors.ok,
                    onTap: () => context.go('/products'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: StatTile(
                    label: 'Por vencer',
                    value: '${sum.expiringSoon}',
                    icon: Icons.hourglass_bottom_rounded,
                    color: GxColors.warn,
                    onTap: () => context.push('/expiring'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: StatTile(
                    label: 'Vencidas',
                    value: '${sum.expired}',
                    icon: Icons.history_rounded,
                    color: GxColors.danger,
                    onTap: () => context.push('/expired'),
                  ),
                ),
              ],
            ),
            if (sum.unconfirmed > 0)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Card(
                  child: ListTile(
                    leading: const Icon(
                      Icons.help_outline_rounded,
                      color: GxColors.warn,
                    ),
                    title: Text('${sum.unconfirmed} garantía(s) por confirmar'),
                    subtitle: const Text(
                      'Confirma la duración con tu póliza para activar los avisos.',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.go('/products'),
                  ),
                ),
              ),
            SectionHeader(
              'Próximas a vencer',
              action: 'Ver todas',
              onAction: () => context.push('/expiring'),
            ),
            ...() {
              final soon = s
                  .byStatus(WarrantyStatus.expiringSoon)
                  .take(2)
                  .toList();
              if (soon.isEmpty) {
                return [
                  const Card(
                    child: ListTile(
                      leading: Icon(
                        Icons.check_circle_rounded,
                        color: GxColors.ok,
                      ),
                      title: Text('Nada vence en los próximos 90 días'),
                    ),
                  ),
                ];
              }
              return [
                for (final p in soon)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: ProductTile(product: p),
                  ),
              ];
            }(),
            SectionHeader(
              'Compras recientes',
              action: 'Historial',
              onAction: () => context.go('/products'),
            ),
            if (recent.isEmpty)
              EmptyState(
                icon: Icons.receipt_long_rounded,
                title: 'Aún no tienes productos',
                body: 'Escanea tu primer ticket o agrégalo manualmente.',
                action: FilledButton(
                  onPressed: () => context.push('/product-form'),
                  child: const Text('Agregar producto'),
                ),
              )
            else
              SizedBox(
                height: 200,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: recent.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 12),
                  itemBuilder: (_, i) => SizedBox(
                    width: 300,
                    child: WalletCard(
                      product: recent[i],
                      index: i,
                      onTap: () => context.push('/product/${recent[i].id}'),
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 16),
            Card(
              child: ListTile(
                leading: const Icon(Icons.savings_rounded, color: GxColors.ok),
                title: const Text(
                  'Mi dinero',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  'Recuperado: ${money.format(s.finance.recoveredConfirmed)} · gasto por categoría',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/finance'),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: ListTile(
                contentPadding: const EdgeInsets.all(16),
                leading: Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    gradient: GxColors.brandGradient,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(Icons.auto_awesome, color: Colors.white),
                ),
                title: const Text(
                  'Asistente Garantix',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: const Text(
                  'Pregunta sobre tus garantías y tus derechos.',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.go('/assistant'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
