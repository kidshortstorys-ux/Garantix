import 'dart:typed_data';

import '../domain/assistant.dart';
import '../domain/models.dart';

/// Contratos de infraestructura. La UI solo conoce estas interfaces;
/// hay una implementación Firebase (producción) y otra en memoria (demo).
abstract class AuthGateway {
  Stream<UserProfile?> watchUser();
  Future<void> signInWithEmail(String email, String password);
  Future<void> signUpWithEmail(String name, String email, String password);
  Future<void> signInWithGoogle();
  Future<void> signInWithApple();
  Future<void> sendPasswordReset(String email);
  Future<void> signOut();

  /// Elimina cuenta y datos (Cloud Function `deleteAccount`).
  Future<void> deleteAccount();
}

abstract class DataGateway {
  Stream<List<Product>> watchProducts(String uid);
  Future<String> saveProduct(String uid, Product product);
  Future<void> deleteProduct(String uid, String productId);

  Stream<List<Claim>> watchClaims(String uid);
  Future<String> saveClaim(String uid, Claim claim);

  Stream<List<AppNotification>> watchNotifications(String uid);
  Future<void> markNotificationRead(String uid, String id);

  /// Sube un comprobante o evidencia y devuelve su ruta privada
  /// (users/{uid}/receipts/...).
  Future<String> uploadReceipt(String uid, Uint8List bytes, String contentType);

  /// Guarda qué avisos quiere el usuario (el servidor los respeta en push).
  Future<void> saveNotificationPrefs(String uid, bool enabled, List<int> days);

  /// Registra la aceptación del aviso de privacidad y términos.
  Future<void> saveConsent(String uid, String version);

  /// Plan Familiar (Cloud Functions). Compartir el plan no comparte datos.
  Future<void> addFamilyMember(String email);
  Future<void> removeFamilyMember(String memberUid);
}

/// Campo extraído por IA con nivel de confianza (0..1).
class Extracted<T> {
  const Extracted(this.value, this.confidence);
  final T? value;
  final double confidence;
  bool get needsReview => value == null || confidence < 0.8;
}

class ScanResult {
  const ScanResult({
    required this.productName,
    required this.brand,
    required this.model,
    required this.price,
    required this.store,
    required this.purchaseDate,
    required this.category,
    required this.warrantyMonths,
    required this.warrantyEvidence,
    this.returnDays,
    this.returnEvidence,
  });
  final Extracted<String> productName;
  final Extracted<String> brand;
  final Extracted<String> model;
  final Extracted<double> price;
  final Extracted<String> store;
  final Extracted<DateTime> purchaseDate;
  final ProductCategory category;

  /// Solo se llena si la garantía aparece IMPRESA en el comprobante.
  final int? warrantyMonths;
  final String? warrantyEvidence;

  /// Solo si el plazo de devolución aparece IMPRESO en el comprobante.
  final int? returnDays;
  final String? returnEvidence;
}

class AiUnavailable implements Exception {
  const AiUnavailable(this.message);
  final String message;
  @override
  String toString() => message;
}

abstract class AiGateway {
  /// `true` si hay backend de IA configurado (Cloud Functions + clave).
  bool get isConfigured;
  Future<ScanResult> scanReceipt(String receiptPath);

  /// Pregunta al asistente con IA. [history] son los mensajes anteriores de
  /// la conversación, para que entienda preguntas de seguimiento.
  Future<AssistantReply> ask(
    String question, {
    String? productId,
    List<ChatTurn> history = const [],
  });
  Future<String> draftClaim(
    String productId,
    String problem,
    ClaimRemedy remedy,
  );
}

abstract class BillingGateway {
  bool get isConfigured;
  Future<Plan> currentPlan();
  Future<Plan> purchase(Plan plan);
  Future<Plan> restore();

  /// URL de administración de la suscripción en la tienda (cancelar/cambiar).
  Future<String?> managementUrl();
}
