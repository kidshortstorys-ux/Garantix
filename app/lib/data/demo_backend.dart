import 'dart:async';
import 'dart:typed_data';

import '../domain/assistant.dart';
import '../domain/consumer_rights.dart';
import '../domain/models.dart';
import 'backend.dart';

/// Implementación EN MEMORIA para el modo demo y las pruebas. No persiste
/// nada fuera del proceso y no simula IA ni pagos: esas funciones informan
/// que requieren configuración.
class DemoStore {
  DemoStore({bool seed = true, DateTime? now}) {
    if (seed) _seed(now ?? DateTime.now());
  }

  final products = <String, Product>{};
  final claims = <String, Claim>{};
  final notifications = <String, AppNotification>{};
  final receipts = <String, Uint8List>{};
  UserProfile? user;
  Plan plan = Plan.free;
  int _seq = 0;
  final _changes = StreamController<void>.broadcast();

  String nextId(String prefix) => '$prefix-${++_seq}';
  void changed() => _changes.add(null);
  Stream<T> watch<T>(T Function() read) async* {
    yield read();
    yield* _changes.stream.map((_) => read());
  }

  void _seed(DateTime now) {
    DateTime ago(int days) => now.subtract(Duration(days: days));
    final seed = [
      Product(
        id: 'p1',
        name: 'iPhone 16 Pro',
        brand: 'Apple',
        model: 'A3083',
        category: ProductCategory.phones,
        price: 27999,
        store: 'Liverpool',
        purchaseDate: ago(300),
        warranty: const WarrantyInfo(
          months: 12,
          source: WarrantySource.manufacturerPolicy,
        ),
      ),
      Product(
        id: 'p2',
        name: 'Refrigerador French Door',
        brand: 'LG',
        model: 'GM78SXT',
        category: ProductCategory.appliances,
        price: 32490,
        store: 'Home Depot',
        purchaseDate: ago(160),
        warranty: const WarrantyInfo(
          months: 24,
          source: WarrantySource.receipt,
          evidenceNote: '"GARANTÍA 2 AÑOS" impreso en ticket',
        ),
      ),
      Product(
        id: 'p3',
        name: 'MacBook Air 13"',
        brand: 'Apple',
        model: 'M4',
        category: ProductCategory.computing,
        price: 24999,
        store: 'Apple Store',
        purchaseDate: ago(410),
        warranty: const WarrantyInfo(
          months: 12,
          source: WarrantySource.manufacturerPolicy,
        ),
      ),
      Product(
        id: 'p4',
        name: 'Audífonos WH-1000XM5',
        brand: 'Sony',
        category: ProductCategory.electronics,
        price: 6999,
        store: 'Amazon México',
        purchaseDate: ago(40),
        warranty: const WarrantyInfo(
          months: null,
          source: WarrantySource.unknown,
        ),
      ),
    ];
    for (final p in seed) {
      products[p.id] = p;
    }
    notifications['n1'] = AppNotification(
      id: 'n1',
      title: 'Tu garantía vence pronto',
      body: 'iPhone 16 Pro: quedan pocos días de garantía.',
      createdAt: ago(1),
      productId: 'p1',
    );
  }
}

class DemoAuth implements AuthGateway {
  DemoAuth(this.store);
  final DemoStore store;
  final _ctrl = StreamController<UserProfile?>.broadcast();

  void _set(UserProfile? u) {
    store.user = u;
    _ctrl.add(u);
  }

  @override
  Stream<UserProfile?> watchUser() async* {
    yield store.user;
    yield* _ctrl.stream;
  }

  @override
  Future<void> signInWithEmail(String email, String password) async {
    if (!email.contains('@') || password.length < 8) {
      throw const AuthFailure(
        'Correo o contraseña inválidos (mínimo 8 caracteres).',
      );
    }
    _set(
      UserProfile(
        uid: 'demo',
        displayName: email.split('@').first,
        email: email,
        plan: store.plan,
      ),
    );
  }

  @override
  Future<void> signUpWithEmail(
    String name,
    String email,
    String password,
  ) async {
    await signInWithEmail(email, password);
    _set(
      UserProfile(
        uid: 'demo',
        displayName: name,
        email: email,
        plan: store.plan,
      ),
    );
  }

  @override
  Future<void> signInWithGoogle() => throw const AuthFailure(
    'Inicio con Google requiere Firebase configurado (USE_FIREBASE=true).',
  );

  @override
  Future<void> signInWithApple() => throw const AuthFailure(
    'Inicio con Apple requiere Firebase configurado (USE_FIREBASE=true).',
  );

  @override
  Future<void> sendPasswordReset(String email) async {}

  @override
  Future<void> signOut() async => _set(null);

  @override
  Future<void> deleteAccount() async {
    store.products.clear();
    store.claims.clear();
    store.notifications.clear();
    store.receipts.clear();
    store.changed();
    _set(null);
  }
}

class AuthFailure implements Exception {
  const AuthFailure(this.message);
  final String message;
  @override
  String toString() => message;
}

class DemoData implements DataGateway {
  DemoData(this.store);
  final DemoStore store;

  List<T> _sorted<T>(Iterable<T> it, DateTime Function(T) by) =>
      it.toList()..sort((a, b) => by(b).compareTo(by(a)));

  @override
  Stream<List<Product>> watchProducts(String uid) =>
      store.watch(() => _sorted(store.products.values, (p) => p.purchaseDate));

  @override
  Future<String> saveProduct(String uid, Product product) async {
    final id = product.id.isEmpty ? store.nextId('p') : product.id;
    store.products[id] = product.copyWith(id: id);
    store.changed();
    return id;
  }

  @override
  Future<void> deleteProduct(String uid, String productId) async {
    store.products.remove(productId);
    store.changed();
  }

  @override
  Stream<List<Claim>> watchClaims(String uid) =>
      store.watch(() => _sorted(store.claims.values, (c) => c.createdAt));

  @override
  Future<String> saveClaim(String uid, Claim claim) async {
    final id = claim.id.isEmpty ? store.nextId('c') : claim.id;
    store.claims[id] = claim.copyWith(id: id);
    store.changed();
    return id;
  }

  @override
  Stream<List<AppNotification>> watchNotifications(String uid) => store.watch(
    () => _sorted(store.notifications.values, (n) => n.createdAt),
  );

  @override
  Future<void> markNotificationRead(String uid, String id) async {
    final n = store.notifications[id];
    if (n != null) store.notifications[id] = n.markRead();
    store.changed();
  }

  @override
  Future<String> uploadReceipt(
    String uid,
    Uint8List bytes,
    String contentType,
  ) async {
    final path = 'users/$uid/receipts/${store.nextId('r')}';
    store.receipts[path] = bytes;
    return path;
  }

  @override
  Future<void> saveNotificationPrefs(
    String uid,
    bool enabled,
    List<int> days,
  ) async {}

  @override
  Future<void> saveConsent(String uid, String version) async {}

  @override
  Future<void> addFamilyMember(String email) => throw const AiUnavailable(
    'El plan Familiar requiere Firebase y una suscripción activa.',
  );

  @override
  Future<void> removeFamilyMember(String memberUid) =>
      throw const AiUnavailable('El plan Familiar requiere Firebase.');
}

class DemoAi implements AiGateway {
  DemoAi(this.store);
  final DemoStore store;

  @override
  bool get isConfigured => false;

  @override
  Future<ScanResult> scanReceipt(String receiptPath) =>
      throw const AiUnavailable(
        'El escaneo con IA requiere Firebase y la clave ANTHROPIC_API_KEY en '
        'Cloud Functions. Captura los datos manualmente.',
      );

  @override
  Future<AssistantReply> ask(
    String question, {
    String? productId,
    List<ChatTurn> history = const [],
  }) async =>
      localReply(question, store.products.values.toList(), history: history);

  @override
  Future<String> draftClaim(
    String productId,
    String problem,
    ClaimRemedy remedy,
  ) async {
    final p = store.products[productId]!;
    return claimLetter(
      product: p,
      customerName: store.user?.displayName ?? 'Titular',
      problem: problem,
      remedy: remedy,
    );
  }
}

class DemoBilling implements BillingGateway {
  DemoBilling(this.store);
  final DemoStore store;
  @override
  bool get isConfigured => false;
  @override
  Future<Plan> currentPlan() async => store.plan;
  @override
  Future<Plan> purchase(Plan plan) => throw const AiUnavailable(
    'Los pagos requieren RevenueCat configurado y productos dados de alta '
    'en App Store Connect / Google Play Console.',
  );
  @override
  Future<Plan> restore() async => store.plan;
  @override
  Future<String?> managementUrl() async => null;
}
