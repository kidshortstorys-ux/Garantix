import 'package:flutter/foundation.dart';
import 'package:purchases_flutter/purchases_flutter.dart';

import '../app/config.dart';
import '../data/backend.dart';
import '../domain/models.dart';

/// Suscripciones móviles con RevenueCat (StoreKit en iOS, Play Billing en
/// Android). Cumple las políticas de las tiendas: dentro de la app los
/// bienes digitales se cobran SOLO con compras integradas. Stripe se usa
/// únicamente en la web (ver functions/src/billing.ts).
///
/// La fuente de verdad del plan es el servidor: el webhook de RevenueCat
/// actualiza `users/{uid}.entitlement`. Aquí solo se refleja el estado.
class RevenueCatBilling implements BillingGateway {
  RevenueCatBilling._();
  static RevenueCatBilling? _instance;

  static String get _key => defaultTargetPlatform == TargetPlatform.iOS
      ? AppConfig.revenueCatIosKey
      : AppConfig.revenueCatAndroidKey;

  static bool get supported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.android) &&
      _key.isNotEmpty;

  /// Configura el SDK con el uid de Firebase como appUserID para que los
  /// webhooks puedan asociar la compra con el usuario.
  static Future<RevenueCatBilling?> init(String uid) async {
    if (!supported) return null;
    if (_instance == null) {
      await Purchases.configure(PurchasesConfiguration(_key)..appUserID = uid);
      _instance = RevenueCatBilling._();
    } else {
      await Purchases.logIn(uid);
    }
    return _instance;
  }

  @override
  bool get isConfigured => true;

  Plan _planFrom(CustomerInfo info) {
    final e = info.entitlements.active[AppConfig.premiumEntitlement];
    if (e == null) return Plan.free;
    return e.productIdentifier.contains('annual')
        ? Plan.premiumAnnual
        : Plan.premiumMonthly;
  }

  @override
  Future<Plan> currentPlan() async =>
      _planFrom(await Purchases.getCustomerInfo());

  @override
  Future<Plan> purchase(Plan plan) async {
    final offerings = await Purchases.getOfferings();
    final packages = offerings.current?.availablePackages ?? const <Package>[];
    final pkg = packages.where(
      (p) => p.storeProduct.identifier.startsWith(plan.storeProductId ?? '-'),
    );
    if (pkg.isEmpty) {
      throw const AiUnavailable(
        'Producto no disponible en la tienda. Revisa la configuración de Offerings en RevenueCat.',
      );
    }
    final result = await Purchases.purchase(PurchaseParams.package(pkg.first));
    return _planFrom(result.customerInfo);
  }

  @override
  Future<Plan> restore() async => _planFrom(await Purchases.restorePurchases());

  @override
  Future<String?> managementUrl() async =>
      (await Purchases.getCustomerInfo()).managementURL;
}
