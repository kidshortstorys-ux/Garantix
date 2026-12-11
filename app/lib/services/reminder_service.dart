import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../domain/models.dart';
import '../domain/warranty_logic.dart';

/// Recordatorios LOCALES en los días que elija el usuario (90, 60, 30, 15, 7
/// o 1 antes del vencimiento) y aviso del fin del plazo de devolución.
/// Funcionan sin conexión y en el plan Free. Los push (FCM) los envía el servidor con la
/// función programada `warrantyReminders` para usuarios con nube activa.
class ReminderService {
  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;

  bool get supported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.android);

  Future<void> init() async {
    if (!supported || _ready) return;
    tzdata.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('America/Mexico_City'));
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(),
      ),
    );
    _ready = true;
  }

  /// Reprograma todos los recordatorios. Id estable por producto+hito.
  Future<void> sync(
    List<Product> products, {
    bool enabled = true,
    Iterable<int> milestones = defaultReminderMilestones,
  }) async {
    if (!supported) return;
    await init();
    await _plugin.cancelAll();
    if (!enabled) return;
    for (final p in products) {
      // Devolución: aviso 2 días antes del último día (o el mismo día si
      // el plazo es muy corto).
      final rd = returnDeadline(p);
      if (rd != null) {
        final now = tz.TZDateTime.now(tz.local);
        var at = tz.TZDateTime(
          tz.local,
          rd.year,
          rd.month,
          rd.day,
          10,
        ).subtract(const Duration(days: 2));
        if (at.isBefore(now)) {
          at = tz.TZDateTime(tz.local, rd.year, rd.month, rd.day, 9);
        }
        if (!at.isBefore(now)) {
          await _plugin.zonedSchedule(
            id: (p.id.hashCode ^ 0x5245) & 0x7fffffff,
            scheduledDate: at,
            title: 'Se acaba el plazo para devolver',
            body:
                '${p.name}: último día ${rd.day}/${rd.month}. Si no te convenció, aún puedes devolverlo.',
            notificationDetails: const NotificationDetails(
              android: AndroidNotificationDetails(
                'returns',
                'Plazos de devolución',
                importance: Importance.high,
              ),
              iOS: DarwinNotificationDetails(),
            ),
            androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
            payload: p.id,
          );
        }
      }
      for (final r in upcomingReminders(p, milestones: milestones)) {
        final at = tz.TZDateTime(tz.local, r.at.year, r.at.month, r.at.day, 10);
        if (at.isBefore(tz.TZDateTime.now(tz.local))) continue;
        await _plugin.zonedSchedule(
          id: (p.id.hashCode ^ r.days) & 0x7fffffff,
          scheduledDate: at,
          title: 'Tu garantía vence en ${r.days} días',
          body: '${p.name} (${p.brand}). Revisa si necesitas hacerla efectiva.',
          notificationDetails: const NotificationDetails(
            android: AndroidNotificationDetails(
              'warranty',
              'Vencimiento de garantías',
              importance: Importance.high,
            ),
            iOS: DarwinNotificationDetails(),
          ),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          payload: p.id,
        );
      }
    }
  }
}
