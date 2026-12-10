import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../data/backend.dart';
import '../domain/models.dart';
import '../domain/warranty_logic.dart';
import '../domain/warranty_logic.dart' as wl show canAddProduct;
import '../services/reminder_service.dart';

/// Estado global de la app. Escucha los gateways y expone datos listos
/// para la UI. Se inyecta con [AppScope].
class AppState extends ChangeNotifier {
  AppState({
    required this.auth,
    required this.data,
    required this.ai,
    required this.billing,
    this.reminders,
    this.isDemo = false,
    this.billingFactory,
  }) {
    _authSub = auth.watchUser().listen(_onUser);
  }

  final AuthGateway auth;
  final DataGateway data;
  final AiGateway ai;
  BillingGateway billing;
  final ReminderService? reminders;
  final bool isDemo;

  /// Crea el gateway de pagos real una vez conocido el uid (RevenueCat).
  final Future<BillingGateway?> Function(String uid)? billingFactory;

  UserProfile? user;
  bool authResolved = false;
  List<Product> products = const [];
  List<Claim> claims = const [];
  List<AppNotification> notifications = const [];
  ThemeMode themeMode = ThemeMode.system;
  bool onboardingDone = false;
  bool remindersEnabled = true;
  bool biometricLock = false;
  Plan? _planOverride;

  StreamSubscription? _authSub;
  final _subs = <StreamSubscription>[];

  Plan get plan => _planOverride ?? user?.plan ?? Plan.free;
  PortfolioSummary get summary => PortfolioSummary.of(products);
  int get unreadCount => notifications.where((n) => !n.read).length;
  bool get canAddProduct => wl.canAddProduct(plan, products.length);

  List<Product> byStatus(WarrantyStatus s) {
    final l = products.where((p) => statusOf(p) == s).toList();
    l.sort((a, b) => (daysLeft(a) ?? 0).compareTo(daysLeft(b) ?? 0));
    if (s == WarrantyStatus.expired) return l.reversed.toList();
    return l;
  }

  Product? productById(String id) {
    for (final p in products) {
      if (p.id == id) return p;
    }
    return null;
  }

  Future<void> _onUser(UserProfile? u) async {
    for (final s in _subs) {
      await s.cancel();
    }
    _subs.clear();
    user = u;
    authResolved = true;
    _planOverride = null;
    if (u == null) {
      products = const [];
      claims = const [];
      notifications = const [];
    } else {
      _subs
        ..add(
          data.watchProducts(u.uid).listen((v) {
            products = v;
            reminders?.sync(v, enabled: remindersEnabled);
            notifyListeners();
          }),
        )
        ..add(
          data.watchClaims(u.uid).listen((v) {
            claims = v;
            notifyListeners();
          }),
        )
        ..add(
          data.watchNotifications(u.uid).listen((v) {
            notifications = v;
            notifyListeners();
          }),
        );
      final b = await billingFactory?.call(u.uid);
      if (b != null) billing = b;
    }
    notifyListeners();
  }

  Future<String> saveProduct(Product p) async {
    final u = user!;
    if (p.id.isEmpty && !canAddProduct) {
      throw StateError(
        'El plan Free permite hasta $freePlanProductLimit productos. Actualiza a Premium para registrar más.',
      );
    }
    return data.saveProduct(u.uid, p);
  }

  Future<void> deleteProduct(String id) => data.deleteProduct(user!.uid, id);
  Future<String> saveClaim(Claim c) => data.saveClaim(user!.uid, c);
  Future<void> markRead(String id) => data.markNotificationRead(user!.uid, id);

  Future<void> markAllRead() async {
    for (final n in notifications.where((n) => !n.read)) {
      await markRead(n.id);
    }
  }

  Future<void> purchase(Plan p) async {
    _planOverride = await billing.purchase(p);
    notifyListeners();
  }

  Future<void> restorePurchases() async {
    _planOverride = await billing.restore();
    notifyListeners();
  }

  void setThemeMode(ThemeMode m) {
    themeMode = m;
    notifyListeners();
  }

  void completeOnboarding() {
    onboardingDone = true;
    notifyListeners();
  }

  void setReminders(bool v) {
    remindersEnabled = v;
    reminders?.sync(products, enabled: v);
    notifyListeners();
  }

  void setBiometric(bool v) {
    biometricLock = v;
    notifyListeners();
  }

  @override
  void dispose() {
    _authSub?.cancel();
    for (final s in _subs) {
      s.cancel();
    }
    super.dispose();
  }
}

class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child})
    : super(notifier: state);

  static AppState of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;

  static AppState read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<AppScope>()!.notifier!;
}
