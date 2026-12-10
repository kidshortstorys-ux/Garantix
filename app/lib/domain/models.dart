/// Modelos de dominio de Garantix. Sin dependencias de Firebase para que
/// puedan probarse de forma aislada y reutilizarse en cualquier backend.
library;

enum ProductCategory {
  electronics('Electrónica'),
  appliances('Electrodomésticos'),
  computing('Cómputo'),
  phones('Telefonía'),
  furniture('Muebles'),
  vehicles('Vehículos y movilidad'),
  tools('Herramientas'),
  fashion('Ropa y accesorios'),
  other('Otros');

  const ProductCategory(this.label);
  final String label;

  static ProductCategory fromName(String? n) => ProductCategory.values
      .firstWhere((c) => c.name == n, orElse: () => ProductCategory.other);
}

/// De dónde proviene la información de la garantía. La IA NUNCA puede
/// marcar una garantía como verificada: solo el comprobante impreso,
/// la póliza del fabricante o la confirmación explícita del usuario.
enum WarrantySource {
  receipt('Impresa en el comprobante'),
  manufacturerPolicy('Póliza del fabricante'),
  userConfirmed('Confirmada por el usuario'),
  legalMinimum('Mínimo legal (LFPC art. 77)'),
  unknown('Sin confirmar');

  const WarrantySource(this.label);
  final String label;

  static WarrantySource fromName(String? n) => WarrantySource.values.firstWhere(
    (c) => c.name == n,
    orElse: () => WarrantySource.unknown,
  );
}

class WarrantyInfo {
  const WarrantyInfo({
    required this.months,
    required this.source,
    this.terms,
    this.evidenceNote,
  });

  /// Duración en meses. `null` = desconocida; se debe pedir confirmación.
  final int? months;
  final WarrantySource source;
  final String? terms;
  final String? evidenceNote;

  bool get isVerified => months != null && source != WarrantySource.unknown;

  Map<String, dynamic> toMap() => {
    'months': months,
    'source': source.name,
    'terms': terms,
    'evidenceNote': evidenceNote,
  };

  factory WarrantyInfo.fromMap(Map<String, dynamic>? m) => WarrantyInfo(
    months: (m?['months'] as num?)?.toInt(),
    source: WarrantySource.fromName(m?['source'] as String?),
    terms: m?['terms'] as String?,
    evidenceNote: m?['evidenceNote'] as String?,
  );
}

class Product {
  const Product({
    required this.id,
    required this.name,
    required this.brand,
    required this.category,
    required this.price,
    required this.store,
    required this.purchaseDate,
    required this.warranty,
    this.model,
    this.serialNumber,
    this.receiptPaths = const [],
    this.notes,
    this.currency = 'MXN',
  });

  final String id;
  final String name;
  final String brand;
  final String? model;
  final String? serialNumber;
  final ProductCategory category;
  final double price;
  final String currency;
  final String store;
  final DateTime purchaseDate;
  final WarrantyInfo warranty;
  final List<String> receiptPaths;
  final String? notes;

  Product copyWith({
    String? id,
    String? name,
    String? brand,
    String? model,
    ProductCategory? category,
    double? price,
    String? store,
    DateTime? purchaseDate,
    WarrantyInfo? warranty,
    List<String>? receiptPaths,
    String? notes,
  }) => Product(
    id: id ?? this.id,
    name: name ?? this.name,
    brand: brand ?? this.brand,
    model: model ?? this.model,
    serialNumber: serialNumber,
    category: category ?? this.category,
    price: price ?? this.price,
    currency: currency,
    store: store ?? this.store,
    purchaseDate: purchaseDate ?? this.purchaseDate,
    warranty: warranty ?? this.warranty,
    receiptPaths: receiptPaths ?? this.receiptPaths,
    notes: notes ?? this.notes,
  );

  Map<String, dynamic> toMap() => {
    'name': name,
    'brand': brand,
    'model': model,
    'serialNumber': serialNumber,
    'category': category.name,
    'price': price,
    'currency': currency,
    'store': store,
    'purchaseDate': purchaseDate.toIso8601String(),
    'warranty': warranty.toMap(),
    'receiptPaths': receiptPaths,
    'notes': notes,
  };

  factory Product.fromMap(String id, Map<String, dynamic> m) => Product(
    id: id,
    name: m['name'] as String? ?? 'Producto',
    brand: m['brand'] as String? ?? '',
    model: m['model'] as String?,
    serialNumber: m['serialNumber'] as String?,
    category: ProductCategory.fromName(m['category'] as String?),
    price: (m['price'] as num?)?.toDouble() ?? 0,
    currency: m['currency'] as String? ?? 'MXN',
    store: m['store'] as String? ?? '',
    purchaseDate:
        DateTime.tryParse(m['purchaseDate']?.toString() ?? '') ??
        DateTime.now(),
    warranty: WarrantyInfo.fromMap(
      (m['warranty'] as Map?)?.cast<String, dynamic>(),
    ),
    receiptPaths:
        (m['receiptPaths'] as List?)?.cast<String>() ?? const <String>[],
    notes: m['notes'] as String?,
  );
}

enum ClaimStatus {
  draft('Borrador'),
  submitted('Enviada'),
  inReview('En revisión'),
  resolved('Resuelta'),
  rejected('Rechazada');

  const ClaimStatus(this.label);
  final String label;
  static ClaimStatus fromName(String? n) => ClaimStatus.values.firstWhere(
    (c) => c.name == n,
    orElse: () => ClaimStatus.draft,
  );
}

enum ClaimRemedy {
  repair('Reparación'),
  replacement('Reposición del producto'),
  refund('Devolución del dinero');

  const ClaimRemedy(this.label);
  final String label;
  static ClaimRemedy fromName(String? n) => ClaimRemedy.values.firstWhere(
    (c) => c.name == n,
    orElse: () => ClaimRemedy.repair,
  );
}

class ClaimEvent {
  const ClaimEvent(this.at, this.status, this.note);
  final DateTime at;
  final ClaimStatus status;
  final String note;
  Map<String, dynamic> toMap() => {
    'at': at.toIso8601String(),
    'status': status.name,
    'note': note,
  };
  factory ClaimEvent.fromMap(Map<String, dynamic> m) => ClaimEvent(
    DateTime.tryParse(m['at']?.toString() ?? '') ?? DateTime.now(),
    ClaimStatus.fromName(m['status'] as String?),
    m['note'] as String? ?? '',
  );
}

class Claim {
  const Claim({
    required this.id,
    required this.productId,
    required this.description,
    required this.remedy,
    required this.status,
    required this.createdAt,
    this.history = const [],
  });

  final String id;
  final String productId;
  final String description;
  final ClaimRemedy remedy;
  final ClaimStatus status;
  final DateTime createdAt;
  final List<ClaimEvent> history;

  Claim withStatus(ClaimStatus s, String note) => Claim(
    id: id,
    productId: productId,
    description: description,
    remedy: remedy,
    status: s,
    createdAt: createdAt,
    history: [...history, ClaimEvent(DateTime.now(), s, note)],
  );

  Map<String, dynamic> toMap() => {
    'productId': productId,
    'description': description,
    'remedy': remedy.name,
    'status': status.name,
    'createdAt': createdAt.toIso8601String(),
    'history': history.map((e) => e.toMap()).toList(),
  };

  factory Claim.fromMap(String id, Map<String, dynamic> m) => Claim(
    id: id,
    productId: m['productId'] as String? ?? '',
    description: m['description'] as String? ?? '',
    remedy: ClaimRemedy.fromName(m['remedy'] as String?),
    status: ClaimStatus.fromName(m['status'] as String?),
    createdAt:
        DateTime.tryParse(m['createdAt']?.toString() ?? '') ?? DateTime.now(),
    history: ((m['history'] as List?) ?? const [])
        .map((e) => ClaimEvent.fromMap((e as Map).cast<String, dynamic>()))
        .toList(),
  );
}

class AppNotification {
  const AppNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.createdAt,
    this.productId,
    this.read = false,
  });
  final String id;
  final String title;
  final String body;
  final DateTime createdAt;
  final String? productId;
  final bool read;

  AppNotification markRead() => AppNotification(
    id: id,
    title: title,
    body: body,
    createdAt: createdAt,
    productId: productId,
    read: true,
  );
}

enum Plan {
  free('GARANTIX FREE', 0, null),
  premiumMonthly('GARANTIX PREMIUM', 99, 'mes'),
  premiumAnnual('GARANTIX PREMIUM ANUAL', 899, 'año');

  const Plan(this.title, this.priceMxn, this.period);
  final String title;
  final int priceMxn;
  final String? period;

  bool get isPremium => this != Plan.free;

  /// Identificador del producto en App Store Connect / Google Play Console.
  String? get storeProductId => switch (this) {
    Plan.free => null,
    Plan.premiumMonthly => 'garantix_premium_monthly',
    Plan.premiumAnnual => 'garantix_premium_annual',
  };
}

class UserProfile {
  const UserProfile({
    required this.uid,
    required this.displayName,
    required this.email,
    required this.plan,
  });
  final String uid;
  final String displayName;
  final String email;
  final Plan plan;

  String get firstName => displayName.trim().split(' ').first;
}
