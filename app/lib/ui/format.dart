import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../app/theme.dart';
import '../domain/models.dart';
import '../domain/warranty_logic.dart';

final money = NumberFormat.currency(
  locale: 'es_MX',
  symbol: r'$',
  decimalDigits: 0,
);
final dateShort = DateFormat('d MMM y', 'es');
final dateLong = DateFormat("d 'de' MMMM 'de' y", 'es');

String daysLabel(Product p) {
  final d = daysLeft(p);
  if (d == null) return 'Garantía sin confirmar';
  if (d < 0) return 'Venció hace ${-d} ${-d == 1 ? 'día' : 'días'}';
  if (d == 0) return 'Vence hoy';
  return '$d ${d == 1 ? 'día' : 'días'} restantes';
}

Color statusColor(WarrantyStatus s) => switch (s) {
  WarrantyStatus.active => GxColors.ok,
  WarrantyStatus.expiringSoon => GxColors.warn,
  WarrantyStatus.expired => GxColors.danger,
  WarrantyStatus.unconfirmed => const Color(0xFF8A94B8),
};

String statusLabel(WarrantyStatus s) => switch (s) {
  WarrantyStatus.active => 'Activa',
  WarrantyStatus.expiringSoon => 'Por vencer',
  WarrantyStatus.expired => 'Vencida',
  WarrantyStatus.unconfirmed => 'Por confirmar',
};

IconData categoryIcon(ProductCategory c) => switch (c) {
  ProductCategory.electronics => Icons.headphones_rounded,
  ProductCategory.appliances => Icons.kitchen_rounded,
  ProductCategory.computing => Icons.laptop_mac_rounded,
  ProductCategory.phones => Icons.smartphone_rounded,
  ProductCategory.furniture => Icons.chair_rounded,
  ProductCategory.vehicles => Icons.pedal_bike_rounded,
  ProductCategory.tools => Icons.handyman_rounded,
  ProductCategory.fashion => Icons.watch_rounded,
  ProductCategory.other => Icons.inventory_2_rounded,
};
