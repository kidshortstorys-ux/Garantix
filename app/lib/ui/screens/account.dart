import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../app/app_state.dart';
import '../../app/config.dart';
import '../../app/theme.dart';
import '../../domain/consumer_rights.dart';
import '../../domain/models.dart';
import '../../domain/warranty_logic.dart';
import '../format.dart';
import '../widgets/common.dart';

/// 10. Centro de notificaciones.
class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final upcoming = [
      for (final p in s.products)
        for (final r in upcomingReminders(
          p,
          milestones: s.remindersEnabled ? s.reminderDays : const [],
        ))
          (p, r),
    ]..sort((a, b) => a.$2.at.compareTo(b.$2.at));
    return Scaffold(
      appBar: AppBar(
        title: const Text('Notificaciones'),
        actions: [
          if (s.unreadCount > 0)
            TextButton(
              onPressed: s.markAllRead,
              child: const Text('Marcar leídas'),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          if (s.notifications.isEmpty)
            const EmptyState(
              icon: Icons.notifications_none_rounded,
              title: 'Sin notificaciones',
              body: 'Aquí verás los avisos de vencimiento y el avance de tus reclamaciones.',
            )
          else
            for (final n in s.notifications)
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: Icon(
                    n.read
                        ? Icons.notifications_none_rounded
                        : Icons.notifications_active_rounded,
                    color: n.read ? null : GxColors.electric,
                  ),
                  title: Text(
                    n.title,
                    style: TextStyle(
                      fontWeight: n.read ? FontWeight.w400 : FontWeight.w700,
                    ),
                  ),
                  subtitle: Text('${n.body}\n${dateShort.format(n.createdAt)}'),
                  isThreeLine: true,
                  onTap: () {
                    s.markRead(n.id);
                    if (n.productId != null) {
                      context.push('/product/${n.productId}');
                    }
                  },
                ),
              ),
          const SectionHeader('Próximos recordatorios'),
          if (upcoming.isEmpty)
            const Text('No hay recordatorios programados.')
          else
            for (final (p, r) in upcoming.take(8))
              ListTile(
                leading: CircleAvatar(child: Text('${r.days}')),
                title: Text(p.name),
                subtitle: Text(
                  '${dateLong.format(r.at)} · aviso de ${r.days} días',
                ),
              ),
        ],
      ),
    );
  }
}

/// 13. Planes y suscripciones.
class PlansScreen extends StatefulWidget {
  const PlansScreen({super.key});
  @override
  State<PlansScreen> createState() => _PlansScreenState();
}

class _PlansScreenState extends State<PlansScreen> {
  Plan _sel = Plan.premiumAnnual;
  bool _busy = false;

  static const _features = {
    Plan.free: [
      'Hasta 5 productos',
      'Guarda tus comprobantes',
      'Avisos de vencimiento y de devolución',
      'Expediente de reclamación en PDF',
      'Captura manual de garantías',
    ],
    Plan.premiumMonthly: [
      'Productos ilimitados',
      'Escaneo de tickets con inteligencia artificial',
      'Respaldo en la nube',
      'Asistente inteligente de reclamaciones',
      'Análisis de cobertura',
      'Sin publicidad',
    ],
    Plan.premiumAnnual: ['Todo lo de Premium', 'Un solo pago al año'],
    Plan.family: [
      'Todo lo de Premium para 5 personas',
      'Cada quien con su cuenta privada: nadie ve los tickets de los demás',
      'Tú agregas o quitas a las personas cuando quieras',
    ],
  };

  String _price(Plan p) => switch (p) {
    Plan.free => r'$0 MXN',
    Plan.premiumAnnual => '\$${p.priceMxn} MXN / año',
    _ => '\$${p.priceMxn} MXN / ${p.period}',
  };

  Future<void> _buy() async {
    final s = AppScope.read(context);
    setState(() => _busy = true);
    try {
      await s.purchase(_sel);
      if (mounted) showSnack(context, '¡Listo! Ya tienes ${s.plan.title}');
    } catch (e) {
      if (mounted) showSnack(context, '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Planes')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const DemoBanner(),
          Text(
            'Tu plan actual: ${s.plan.title}',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          if (s.user?.familyOwner != null)
            const Text(
              'Tu Premium viene del plan Familiar de otra persona.',
              style: TextStyle(fontSize: 13),
            ),
          if (!s.plan.isPremium) ...[
            const SizedBox(height: 10),
            Card(
              color: GxColors.ok.withValues(alpha: .12),
              child: const ListTile(
                leading: Icon(Icons.card_giftcard_rounded, color: GxColors.ok),
                title: Text(
                  'Prueba $trialDays días gratis',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  'Solo la primera vez que te suscribes. La tienda te muestra las condiciones antes de cobrar '
                  'y puedes cancelar antes de que termine la prueba sin pagar nada.',
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          for (final p in Plan.values)
            GestureDetector(
              onTap: p == Plan.free ? null : () => setState(() => _sel = p),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  gradient: p == _sel ? GxColors.brandGradient : null,
                  color: p == _sel ? null : Theme.of(context).cardTheme.color,
                  borderRadius: BorderRadius.circular(22),
                ),
                child: DefaultTextStyle.merge(
                  style: TextStyle(color: p == _sel ? Colors.white : null),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              p.title,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 16,
                              ),
                            ),
                          ),
                          if (p == Plan.premiumAnnual)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: GxColors.ok,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                'Ahorra \$${annualSavingsMxn()}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _price(p),
                        style: const TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      if (p == Plan.premiumAnnual)
                        Text(
                          'Equivale a \$${(p.priceMxn / 12).toStringAsFixed(0)} MXN al mes',
                        ),
                      if (p == Plan.family)
                        Text(
                          'Equivale a \$${(p.priceMxn / p.seats).toStringAsFixed(0)} MXN por persona',
                        ),
                      const SizedBox(height: 8),
                      for (final f in _features[p]!)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Row(
                            children: [
                              Icon(
                                Icons.check_rounded,
                                size: 18,
                                color: p == _sel ? Colors.white : GxColors.ok,
                              ),
                              const SizedBox(width: 8),
                              Expanded(child: Text(f)),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          FilledButton(
            onPressed: _busy || s.plan == _sel ? null : _buy,
            child: Text(
              s.plan == _sel
                  ? 'Plan activo'
                  : s.plan.isPremium
                  ? 'Cambiar a ${_sel.title}'
                  : 'Probar $trialDays días gratis',
            ),
          ),
          if (s.user?.ownsFamilyPlan ?? false)
            TextButton.icon(
              onPressed: () => context.push('/family'),
              icon: const Icon(Icons.group_rounded),
              label: const Text('Administrar mi familia'),
            ),
          TextButton(
            onPressed: () async {
              try {
                await s.restorePurchases();
                if (context.mounted) showSnack(context, 'Compras restauradas');
              } catch (e) {
                if (context.mounted) showSnack(context, '$e');
              }
            },
            child: const Text('Restaurar compras'),
          ),
          TextButton(
            onPressed: () async {
              final url = await s.billing.managementUrl();
              if (context.mounted) {
                showSnack(
                  context,
                  url ?? 'Administra o cancela tu suscripción desde los ajustes de tu cuenta de App Store o Google Play.',
                );
              }
            },
            child: const Text('Administrar o cancelar suscripción'),
          ),
          const SizedBox(height: 8),
          const Text(
            'Precios en pesos mexicanos con IVA incluido. Al terminar la prueba gratis se cobra el plan elegido. '
            'La suscripción se renueva automáticamente al final de cada periodo salvo que la canceles al menos 24 horas antes '
            'desde la configuración de tu cuenta de la tienda. El cobro se realiza a tu cuenta de App Store o Google Play.',
            style: TextStyle(fontSize: 12),
          ),
        ],
      ),
    );
  }
}

/// 14. Perfil del usuario.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final u = s.user;
    final sum = s.summary;
    return Scaffold(
      appBar: AppBar(title: const Text('Perfil')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 34,
                backgroundColor: GxColors.electric,
                child: Text(
                  (u?.displayName.isNotEmpty ?? false)
                      ? u!.displayName[0].toUpperCase()
                      : '?',
                  style: const TextStyle(
                    fontSize: 28,
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      u?.displayName ?? '',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(u?.email ?? ''),
                    const SizedBox(height: 4),
                    Text(
                      s.plan.title,
                      style: const TextStyle(
                        color: GxColors.violet,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: StatTile(
                  label: 'Productos',
                  value: '${s.products.length}',
                  icon: Icons.inventory_2_rounded,
                  color: GxColors.electric,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: StatTile(
                  label: 'Protegido',
                  value: money.format(sum.totalValue),
                  icon: Icons.shield_rounded,
                  color: GxColors.violet,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Card(
            child: Column(
              children: [
                _nav(
                  context,
                  Icons.workspace_premium_rounded,
                  'Planes y suscripción',
                  '/plans',
                ),
                _nav(context, Icons.savings_rounded, 'Mi dinero', '/finance'),
                if (u?.ownsFamilyPlan ?? false)
                  _nav(context, Icons.group_rounded, 'Mi familia', '/family'),
                _nav(
                  context,
                  Icons.gavel_rounded,
                  'Centro de reclamaciones',
                  '/claims',
                ),
                _nav(
                  context,
                  Icons.notifications_rounded,
                  'Notificaciones',
                  '/notifications',
                ),
                _nav(
                  context,
                  Icons.hourglass_bottom_rounded,
                  'Próximas a vencer',
                  '/expiring',
                ),
                _nav(
                  context,
                  Icons.history_rounded,
                  'Garantías vencidas',
                  '/expired',
                ),
                _nav(
                  context,
                  Icons.settings_rounded,
                  'Configuración y privacidad',
                  '/settings',
                ),
                _nav(context, Icons.help_rounded, 'Centro de ayuda', '/help'),
              ],
            ),
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: s.auth.signOut,
            icon: const Icon(Icons.logout_rounded),
            label: const Text('Cerrar sesión'),
          ),
        ],
      ),
    );
  }

  Widget _nav(BuildContext c, IconData i, String t, String r) => ListTile(
    leading: Icon(i),
    title: Text(t),
    trailing: const Icon(Icons.chevron_right),
    onTap: () => c.push(r),
  );
}

/// 15. Configuración y privacidad.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Configuración y privacidad')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const SectionHeader('Apariencia'),
          SegmentedButton<ThemeMode>(
            segments: const [
              ButtonSegment(
                value: ThemeMode.system,
                label: Text('Sistema'),
                icon: Icon(Icons.brightness_auto),
              ),
              ButtonSegment(
                value: ThemeMode.light,
                label: Text('Claro'),
                icon: Icon(Icons.light_mode),
              ),
              ButtonSegment(
                value: ThemeMode.dark,
                label: Text('Oscuro'),
                icon: Icon(Icons.dark_mode),
              ),
            ],
            selected: {s.themeMode},
            onSelectionChanged: (v) => s.setThemeMode(v.first),
          ),
          const SectionHeader('Notificaciones'),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  value: s.remindersEnabled,
                  onChanged: s.setReminders,
                  title: const Text('Recordatorios de vencimiento'),
                  subtitle: Text(
                    s.remindersEnabled
                        ? '${milestonesLabel(s.reminderDays)} antes'
                        : 'Desactivados',
                  ),
                ),
                if (s.remindersEnabled)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('¿Cuántos días antes quieres el aviso?'),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final d in allReminderMilestones)
                              FilterChip(
                                label: Text(d == 1 ? '1 día' : '$d días'),
                                selected: s.reminderDays.contains(d),
                                onSelected: (v) => s.setReminderDay(d, v),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                const ListTile(
                  leading: Icon(Icons.assignment_return_rounded),
                  title: Text('Plazo de devolución'),
                  subtitle: Text(
                    'Si registras cuántos días tienes para devolver, te avisamos 2 días antes de que termine.',
                  ),
                ),
              ],
            ),
          ),
          const SectionHeader('Seguridad'),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  value: s.biometricLock,
                  onChanged: s.setBiometric,
                  title: const Text('Bloqueo con Face ID / huella'),
                  subtitle: const Text(
                    'Se solicitará al abrir la app (requiere integrar local_auth en producción).',
                  ),
                ),
                const ListTile(
                  leading: Icon(Icons.lock_rounded),
                  title: Text('Cifrado'),
                  subtitle: Text(
                    'Datos cifrados en tránsito (TLS) y en reposo en Google Cloud. Comprobantes privados por usuario.',
                  ),
                ),
              ],
            ),
          ),
          const SectionHeader('Privacidad'),
          Card(
            child: Column(
              children: [
                const ListTile(
                  leading: Icon(Icons.policy_rounded),
                  title: Text('Aviso de privacidad'),
                  subtitle: Text(AppConfig.privacyNoticeUrl),
                ),
                const ListTile(
                  leading: Icon(Icons.description_rounded),
                  title: Text('Términos de uso'),
                  subtitle: Text(AppConfig.termsUrl),
                ),
                ListTile(
                  leading: const Icon(Icons.verified_user_rounded),
                  title: const Text('Tu consentimiento'),
                  subtitle: Text(
                    s.hasConsent
                        ? 'Aceptaste el aviso de privacidad (versión ${s.consentVersion}).'
                        : 'Pendiente',
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.download_rounded),
                  title: const Text('Descargar mis datos'),
                  subtitle: const Text(
                    'Copia de tus productos, reclamaciones y preferencias en un archivo (JSON).',
                  ),
                  onTap: () => exportMyData(context),
                ),
                const ListTile(
                  leading: Icon(Icons.mail_outline_rounded),
                  title: Text('Derechos ARCO'),
                  subtitle: Text(
                    'Acceso, rectificación, cancelación u oposición: escribe a ${AppConfig.supportEmail}',
                  ),
                ),
                ListTile(
                  leading: const Icon(
                    Icons.delete_forever_rounded,
                    color: GxColors.danger,
                  ),
                  title: const Text(
                    'Eliminar mi cuenta y mis datos',
                    style: TextStyle(color: GxColors.danger),
                  ),
                  subtitle: const Text(
                    'Borra productos, comprobantes, reclamaciones y tu cuenta.',
                  ),
                  onTap: () async {
                    final ok = await showDialog<bool>(
                      context: context,
                      builder: (c) => AlertDialog(
                        title: const Text('¿Eliminar tu cuenta?'),
                        content: const Text(
                          'Se eliminarán de forma permanente todos tus datos y comprobantes. '
                          'Si tienes una suscripción activa, cancélala también en tu tienda de aplicaciones.',
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(c, false),
                            child: const Text('Cancelar'),
                          ),
                          FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: GxColors.danger,
                              minimumSize: const Size(0, 44),
                            ),
                            onPressed: () => Navigator.pop(c, true),
                            child: const Text('Eliminar'),
                          ),
                        ],
                      ),
                    );
                    if (ok == true) {
                      try {
                        await s.auth.deleteAccount();
                      } catch (e) {
                        if (context.mounted) showSnack(context, '$e');
                      }
                    }
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 16. Centro de ayuda.
class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key});
  static const _faq = [
    (
      '¿La IA puede inventar la garantía de mi producto?',
      'No. Solo registramos plazos impresos en tu comprobante, de la póliza del fabricante o confirmados por ti. Si no hay información verificable, te pedimos confirmarla.',
    ),
    (
      '¿Quién puede ver mis tickets?',
      'Solo tú. Cada comprobante se guarda en una carpeta privada ligada a tu cuenta; ni otros usuarios ni terceros pueden acceder.',
    ),
    (
      '¿Cómo cancelo Premium?',
      'Desde la configuración de suscripciones de tu cuenta de App Store o Google Play. Conservas Premium hasta el final del periodo pagado.',
    ),
    (
      '¿Qué pasa si supero 5 productos en Free?',
      'Tus productos se conservan; para registrar más necesitas Premium.',
    ),
    (
      '¿Cuándo recibo avisos?',
      'Tú eliges: 90, 60, 30, 15, 7 o 1 día antes del vencimiento de cada garantía confirmada '
          '(por defecto 90, 30 y 7). Cámbialo en Configuración.',
    ),
    (
      '¿Cuánto cuesta Premium?',
      '\$49 MXN al mes o \$399 MXN al año. El plan Familiar cuesta \$79 MXN al mes para 5 personas. '
          'La primera vez tienes 14 días gratis.',
    ),
    (
      '¿En el plan Familiar los demás ven mis tickets?',
      'No. Compartes el plan, no tus datos. Cada persona tiene su propia cuenta privada.',
    ),
    (
      '¿De dónde sale el dinero recuperado en "Mi dinero"?',
      'Solo de lo que tú anotas al cerrar una reclamación aceptada. El valor cubierto por garantía no es un ahorro hasta que la hagas efectiva.',
    ),
  ];
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Centro de ayuda')),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        for (final (q, a) in _faq)
          Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ExpansionTile(
              shape: const Border(),
              title: Text(
                q,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              children: [Text(a)],
            ),
          ),
        const SectionHeader('Contacto'),
        const Card(
          child: Column(
            children: [
              ListTile(
                leading: Icon(Icons.mail_rounded),
                title: Text('Soporte Garantix'),
                subtitle: Text(AppConfig.supportEmail),
              ),
              ListTile(
                leading: Icon(Icons.support_agent_rounded),
                title: Text('Profeco · Teléfono del Consumidor'),
                subtitle: Text(profecoPhone),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

/// Diálogo reutilizable para pedir plan Premium.
Future<void> askUpgrade(BuildContext context, Plan current) async {
  if (current.isPremium) return;
  context.push('/plans');
}

/// Comparte una copia de los datos del usuario (acceso/portabilidad, ARCO).
Future<void> exportMyData(BuildContext context) async {
  final s = AppScope.read(context);
  final json = s.exportJson();
  try {
    await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile.fromData(
            utf8.encode(json),
            mimeType: 'application/json',
            name: 'garantix-mis-datos.json',
          ),
        ],
        fileNameOverrides: const ['garantix-mis-datos.json'],
        subject: 'Mis datos de Garantix',
      ),
    );
  } catch (_) {
    await Clipboard.setData(ClipboardData(text: json));
    if (context.mounted) {
      showSnack(context, 'Tus datos se copiaron al portapapeles.');
    }
  }
}

/// Aviso de privacidad y consentimiento (se pide una vez por versión).
class ConsentScreen extends StatefulWidget {
  const ConsentScreen({super.key});
  @override
  State<ConsentScreen> createState() => _ConsentScreenState();
}

class _ConsentScreenState extends State<ConsentScreen> {
  bool _privacy = false;
  bool _terms = false;

  static const _points = [
    (
      Icons.lock_rounded,
      'Tus datos son tuyos',
      'Tus tickets y productos se guardan en una carpeta privada. Ninguna otra persona puede verlos, '
          'ni siquiera quienes compartan contigo el plan Familiar.',
    ),
    (
      Icons.auto_awesome,
      'Uso de inteligencia artificial',
      'Si usas el escaneo o el asistente, la imagen o tu pregunta se envían a nuestro proveedor de IA '
          'solo para darte la respuesta. No usamos tus documentos para entrenar modelos.',
    ),
    (
      Icons.credit_card_off_rounded,
      'Sin datos bancarios',
      'Los pagos los procesa App Store o Google Play. Garantix no guarda tu tarjeta.',
    ),
    (
      Icons.download_rounded,
      'Control total',
      'Puedes descargar tus datos o borrar tu cuenta cuando quieras desde Configuración.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const Align(
              alignment: Alignment.centerLeft,
              child: GxLogo(size: 44),
            ),
            const SizedBox(height: 16),
            const Text(
              'Antes de empezar',
              style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            const Text('Esto es lo que hacemos con tu información:'),
            const SizedBox(height: 16),
            for (final (icon, title, body) in _points)
              Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: ListTile(
                  leading: Icon(icon, color: GxColors.electric),
                  title: Text(
                    title,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(body),
                ),
              ),
            CheckboxListTile(
              key: const Key('consent-privacy'),
              value: _privacy,
              onChanged: (v) => setState(() => _privacy = v ?? false),
              controlAffinity: ListTileControlAffinity.leading,
              title: const Text('Leí y acepto el Aviso de privacidad'),
              subtitle: const Text(AppConfig.privacyNoticeUrl),
            ),
            CheckboxListTile(
              key: const Key('consent-terms'),
              value: _terms,
              onChanged: (v) => setState(() => _terms = v ?? false),
              controlAffinity: ListTileControlAffinity.leading,
              title: const Text('Acepto los Términos de uso'),
              subtitle: const Text(AppConfig.termsUrl),
            ),
            const SizedBox(height: 12),
            FilledButton(
              key: const Key('consent-accept'),
              onPressed: _privacy && _terms ? s.acceptConsent : null,
              child: const Text('Aceptar y continuar'),
            ),
            TextButton(
              onPressed: s.auth.signOut,
              child: const Text('No acepto, salir'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Plan Familiar: el titular agrega o quita personas.
class FamilyScreen extends StatefulWidget {
  const FamilyScreen({super.key});
  @override
  State<FamilyScreen> createState() => _FamilyScreenState();
}

class _FamilyScreenState extends State<FamilyScreen> {
  final _email = TextEditingController();
  bool _busy = false;

  Future<void> _run(Future<void> Function() f, String ok) async {
    setState(() => _busy = true);
    try {
      await f();
      if (mounted) showSnack(context, ok);
    } catch (e) {
      if (mounted) showSnack(context, '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final u = s.user;
    final members = u?.familyMembers ?? const <FamilyMember>[];
    final free = Plan.family.seats - 1 - members.length;
    return Scaffold(
      appBar: AppBar(title: const Text('Mi familia')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const DemoBanner(),
          if (u?.familyOwner != null) ...[
            const Text(
              'Estás en el plan Familiar de otra persona. Tu cuenta y tus tickets siguen siendo privados.',
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: _busy
                  ? null
                  : () => _run(
                      () => s.removeFamilyMember(u!.uid),
                      'Saliste del plan Familiar',
                    ),
              child: const Text('Salir del plan Familiar'),
            ),
          ] else if (!(u?.ownsFamilyPlan ?? false)) ...[
            const Text(
              'Con GARANTIX FAMILIAR (\$79 MXN al mes) compartes Premium con hasta 4 personas más. '
              'Cada quien conserva su cuenta privada.',
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () => context.push('/plans'),
              child: const Text('Ver planes'),
            ),
          ] else ...[
            Text(
              'Lugares disponibles: $free de ${Plan.family.seats - 1}',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            const Text(
              'La persona primero debe crear su cuenta en Garantix. Solo compartes el plan: no verá tus productos ni tú los suyos.',
              style: TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 12),
            for (final m in members)
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: const Icon(Icons.person_rounded),
                  title: Text(m.email),
                  trailing: IconButton(
                    tooltip: 'Quitar',
                    icon: const Icon(Icons.person_remove_rounded),
                    onPressed: _busy
                        ? null
                        : () => _run(
                            () => s.removeFamilyMember(m.uid),
                            'Persona quitada del plan',
                          ),
                  ),
                ),
              ),
            if (free > 0) ...[
              const SizedBox(height: 8),
              TextField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Correo de la persona',
                ),
              ),
              const SizedBox(height: 10),
              FilledButton.icon(
                onPressed: _busy
                    ? null
                    : () => _run(() async {
                        await s.addFamilyMember(_email.text.trim());
                        _email.clear();
                      }, 'Persona agregada'),
                icon: const Icon(Icons.person_add_rounded),
                label: const Text('Agregar a mi plan'),
              ),
            ],
          ],
        ],
      ),
    );
  }
}
