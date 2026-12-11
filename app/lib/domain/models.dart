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

/// Plazo para devolver o cambiar el producto en la tienda. Solo se registra
/// si está impreso en el comprobante o si el usuario lo confirma; nunca se
/// supone a partir de la política general de una tienda.
class ReturnPolicy {
  const ReturnPolicy({
    required this.days,
    required this.source,
    this.evidenceNote,
  });
  final int days;

  /// `receipt` o `userConfirmed`.
  final WarrantySource source;
  final String? evidenceNote;

  Map<String, dynamic> toMap() => {
    'days': days,
    'source': source.name,
    'evidenceNote': evidenceNote,
  };

  static ReturnPolicy? fromMap(Map<String, dynamic>? m) {
    final d = (m?['days'] as num?)?.toInt();
    if (d == null || d < 1) return null;
    return ReturnPolicy(
      days: d,
      source: WarrantySource.fromName(m?['source'] as String?),
      evidenceNote: m?['evidenceNote'] as String?,
    );
  }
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
    this.returnPolicy,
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
  final ReturnPolicy? returnPolicy;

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
    ReturnPolicy? returnPolicy,
    bool clearReturnPolicy = false,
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
    returnPolicy: clearReturnPolicy ? null : returnPolicy ?? this.returnPolicy,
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
    'returnPolicy': returnPolicy?.toMap(),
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
    returnPolicy: ReturnPolicy.fromMap(
      (m['returnPolicy'] as Map?)?.cast<String, dynamic>(),
    ),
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
  const ClaimEvent(
    this.at,
    this.status,
    this.note, {
    this.fromMerchant = false,
  });
  final DateTime at;
  final ClaimStatus status;
  final String note;

  /// `true` si es la respuesta del comercio o fabricante (bitácora).
  final bool fromMerchant;
  Map<String, dynamic> toMap() => {
    'at': at.toIso8601String(),
    'status': status.name,
    'note': note,
    if (fromMerchant) 'fromMerchant': true,
  };
  factory ClaimEvent.fromMap(Map<String, dynamic> m) => ClaimEvent(
    DateTime.tryParse(m['at']?.toString() ?? '') ?? DateTime.now(),
    ClaimStatus.fromName(m['status'] as String?),
    m['note'] as String? ?? '',
    fromMerchant: m['fromMerchant'] == true,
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
    this.evidencePaths = const [],
    this.recoveredAmount,
    this.letter,
  });

  final String id;
  final String productId;
  final String description;
  final ClaimRemedy remedy;
  final ClaimStatus status;
  final DateTime createdAt;
  final List<ClaimEvent> history;

  /// Fotos o documentos de la falla (rutas privadas en Storage).
  final List<String> evidencePaths;

  /// Dinero recuperado que el USUARIO confirma (reembolso o valor repuesto).
  final double? recoveredAmount;

  /// Texto de la solicitud generada.
  final String? letter;

  bool get isClosed =>
      status == ClaimStatus.resolved || status == ClaimStatus.rejected;

  Claim copyWith({
    String? id,
    ClaimStatus? status,
    List<ClaimEvent>? history,
    List<String>? evidencePaths,
    double? recoveredAmount,
  }) => Claim(
    id: id ?? this.id,
    productId: productId,
    description: description,
    remedy: remedy,
    status: status ?? this.status,
    createdAt: createdAt,
    history: history ?? this.history,
    evidencePaths: evidencePaths ?? this.evidencePaths,
    recoveredAmount: recoveredAmount ?? this.recoveredAmount,
    letter: letter,
  );

  Claim withStatus(ClaimStatus s, String note) => copyWith(
    status: s,
    history: [...history, ClaimEvent(DateTime.now(), s, note)],
  );

  /// Registra lo que respondió la tienda o el fabricante.
  Claim withMerchantResponse(String note) => copyWith(
    history: [
      ...history,
      ClaimEvent(DateTime.now(), status, note, fromMerchant: true),
    ],
  );

  Map<String, dynamic> toMap() => {
    'productId': productId,
    'description': description,
    'remedy': remedy.name,
    'status': status.name,
    'createdAt': createdAt.toIso8601String(),
    'history': history.map((e) => e.toMap()).toList(),
    'evidencePaths': evidencePaths,
    'recoveredAmount': recoveredAmount,
    'letter': letter,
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
    evidencePaths:
        (m['evidencePaths'] as List?)?.cast<String>() ?? const <String>[],
    recoveredAmount: (m['recoveredAmount'] as num?)?.toDouble(),
    letter: m['letter'] as String?,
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
  premiumMonthly('GARANTIX PREMIUM', 49, 'mes'),
  premiumAnnual('GARANTIX PREMIUM ANUAL', 399, 'año'),
  family('GARANTIX FAMILIAR', 79, 'mes');

  const Plan(this.title, this.priceMxn, this.period);
  final String title;
  final int priceMxn;
  final String? period;

  bool get isPremium => this != Plan.free;

  /// Personas que comparten el plan (incluye al titular).
  int get seats => this == Plan.family ? 5 : 1;

  /// Identificador del producto en App Store Connect / Google Play Console.
  /// La prueba gratuita de [trialDays] días se configura en cada tienda como
  /// "oferta introductoria"; la app solo la anuncia.
  String? get storeProductId => switch (this) {
    Plan.free => null,
    Plan.premiumMonthly => 'garantix_premium_monthly',
    Plan.premiumAnnual => 'garantix_premium_annual',
    Plan.family => 'garantix_family_monthly',
  };

  /// Interpreta el identificador de producto de la tienda.
  static Plan fromStoreProduct(String id) {
    if (id.contains('family')) return Plan.family;
    if (id.contains('annual')) return Plan.premiumAnnual;
    return Plan.premiumMonthly;
  }
}

/// Días de prueba gratuita anunciados (configurados en las tiendas).
const trialDays = 14;

class FamilyMember {
  const FamilyMember(this.uid, this.email);
  final String uid;
  final String email;
}

class UserProfile {
  const UserProfile({
    required this.uid,
    required this.displayName,
    required this.email,
    required this.plan,
    this.familyOwner,
    this.familyMembers = const [],
  });
  final String uid;
  final String displayName;
  final String email;
  final Plan plan;

  /// Si el Premium viene del plan Familiar de otra persona: su uid.
  final String? familyOwner;

  /// Personas que este usuario (titular) agregó a su plan Familiar.
  final List<FamilyMember> familyMembers;

  bool get ownsFamilyPlan => plan == Plan.family && familyOwner == null;

  String get firstName => displayName.trim().split(' ').first;
}
