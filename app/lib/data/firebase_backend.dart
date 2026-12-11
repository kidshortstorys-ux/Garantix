import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';

import '../app/config.dart';
import '../domain/assistant.dart';
import '../domain/models.dart';
import 'backend.dart';
import 'demo_backend.dart' show AuthFailure;

/// Implementación de producción sobre Firebase.
/// Toda la información vive bajo `users/{uid}/...`; las reglas de Firestore
/// y Storage impiden que un usuario lea o escriba datos de otro.
class FirebaseAuthGateway implements AuthGateway {
  FirebaseAuthGateway(this._functions);
  final FirebaseFunctions _functions;
  FirebaseAuth get _auth => FirebaseAuth.instance;
  FirebaseFirestore get _db => FirebaseFirestore.instance;

  @override
  Stream<UserProfile?> watchUser() => _auth.userChanges().asyncExpand((u) {
    if (u == null) return Stream.value(null);
    return _db.doc('users/${u.uid}').snapshots().map((s) {
      final d = s.data() ?? const {};
      final ent = (d['entitlement'] as Map?)?.cast<String, dynamic>();
      final plan = Plan.values.firstWhere(
        (p) => p.name == ent?['plan'] && ent?['active'] == true,
        orElse: () => Plan.free,
      );
      final fam = (d['family'] as Map?)?['members'] as List? ?? const [];
      return UserProfile(
        uid: u.uid,
        displayName:
            u.displayName ?? (d['displayName'] as String?) ?? 'Usuario',
        email: u.email ?? '',
        plan: plan,
        familyOwner: ent?['source'] == 'family'
            ? (((d['billing'] as Map?)?['family'] as Map?)?['familyOwner']
                  as String?)
            : null,
        familyMembers: [
          for (final m in fam.whereType<Map>())
            FamilyMember('${m['uid']}', '${m['email'] ?? ''}'),
        ],
      );
    });
  });

  Future<T> _wrap<T>(Future<T> Function() f) async {
    try {
      return await f();
    } on FirebaseAuthException catch (e) {
      throw AuthFailure(switch (e.code) {
        'invalid-credential' ||
        'wrong-password' ||
        'user-not-found' => 'Correo o contraseña incorrectos.',
        'email-already-in-use' => 'Ya existe una cuenta con ese correo.',
        'weak-password' => 'La contraseña es demasiado débil.',
        'too-many-requests' => 'Demasiados intentos. Intenta más tarde.',
        _ => e.message ?? 'No se pudo iniciar sesión.',
      });
    }
  }

  @override
  Future<void> signInWithEmail(String email, String password) => _wrap(
    () => _auth.signInWithEmailAndPassword(email: email, password: password),
  );

  @override
  Future<void> signUpWithEmail(String name, String email, String password) =>
      _wrap(() async {
        final c = await _auth.createUserWithEmailAndPassword(
          email: email,
          password: password,
        );
        await c.user?.updateDisplayName(name);
        await c.user?.sendEmailVerification();
        // El documento users/{uid} lo crea la función onUserCreated.
      });

  @override
  Future<void> signInWithGoogle() =>
      _wrap(() => _auth.signInWithProvider(GoogleAuthProvider()));

  @override
  Future<void> signInWithApple() => _wrap(
    () => _auth.signInWithProvider(
      AppleAuthProvider()
        ..addScope('email')
        ..addScope('name'),
    ),
  );

  @override
  Future<void> sendPasswordReset(String email) =>
      _wrap(() => _auth.sendPasswordResetEmail(email: email));

  @override
  Future<void> signOut() => _auth.signOut();

  @override
  Future<void> deleteAccount() async {
    await _functions.httpsCallable('deleteAccount').call<void>();
    await _auth.signOut();
  }
}

class FirestoreDataGateway implements DataGateway {
  FirestoreDataGateway(this._functions);
  final FirebaseFunctions _functions;
  FirebaseFirestore get _db => FirebaseFirestore.instance;
  CollectionReference<Map<String, dynamic>> _col(String uid, String name) =>
      _db.collection('users/$uid/$name');

  @override
  Stream<List<Product>> watchProducts(String uid) => _col(uid, 'products')
      .orderBy('purchaseDate', descending: true)
      .snapshots()
      .map((q) => q.docs.map((d) => Product.fromMap(d.id, d.data())).toList());

  @override
  Future<String> saveProduct(String uid, Product product) async {
    final data = {
      ...product.toMap(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
    if (product.id.isEmpty) {
      final ref = await _col(
        uid,
        'products',
      ).add({...data, 'createdAt': FieldValue.serverTimestamp()});
      return ref.id;
    }
    await _col(
      uid,
      'products',
    ).doc(product.id).set(data, SetOptions(merge: true));
    return product.id;
  }

  @override
  Future<void> deleteProduct(String uid, String productId) =>
      _col(uid, 'products').doc(productId).delete();

  @override
  Stream<List<Claim>> watchClaims(String uid) => _col(uid, 'claims')
      .orderBy('createdAt', descending: true)
      .snapshots()
      .map((q) => q.docs.map((d) => Claim.fromMap(d.id, d.data())).toList());

  @override
  Future<String> saveClaim(String uid, Claim claim) async {
    if (claim.id.isEmpty) {
      return (await _col(uid, 'claims').add(claim.toMap())).id;
    }
    await _col(uid, 'claims').doc(claim.id).set(claim.toMap());
    return claim.id;
  }

  @override
  Stream<List<AppNotification>> watchNotifications(String uid) =>
      _col(uid, 'notifications')
          .orderBy('createdAt', descending: true)
          .limit(100)
          .snapshots()
          .map(
            (q) => q.docs.map((d) {
              final m = d.data();
              return AppNotification(
                id: d.id,
                title: m['title'] as String? ?? '',
                body: m['body'] as String? ?? '',
                createdAt:
                    (m['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
                productId: m['productId'] as String?,
                read: m['read'] == true,
              );
            }).toList(),
          );

  @override
  Future<void> markNotificationRead(String uid, String id) =>
      _col(uid, 'notifications').doc(id).update({'read': true});

  @override
  Future<String> uploadReceipt(
    String uid,
    Uint8List bytes,
    String contentType,
  ) async {
    final ext = contentType == 'application/pdf' ? 'pdf' : 'jpg';
    final path =
        'users/$uid/receipts/${DateTime.now().millisecondsSinceEpoch}.$ext';
    await FirebaseStorage.instance
        .ref(path)
        .putData(bytes, SettableMetadata(contentType: contentType));
    return path;
  }

  @override
  Future<void> saveNotificationPrefs(
    String uid,
    bool enabled,
    List<int> days,
  ) => _db.doc('users/$uid').update({
    'notificationPrefs': {'reminders': enabled, 'days': days},
  });

  @override
  Future<void> saveConsent(String uid, String version) =>
      _db.doc('users/$uid').update({
        'consent': {'version': version, 'at': FieldValue.serverTimestamp()},
      });

  Future<void> _call(String name, Map<String, dynamic> data) async {
    try {
      await _functions.httpsCallable(name).call<void>(data);
    } on FirebaseFunctionsException catch (e) {
      throw AiUnavailable(e.message ?? 'No se pudo completar la operación.');
    }
  }

  @override
  Future<void> addFamilyMember(String email) =>
      _call('familyAddMember', {'email': email});

  @override
  Future<void> removeFamilyMember(String memberUid) =>
      _call('familyRemoveMember', {'uid': memberUid});
}

/// La IA corre exclusivamente en Cloud Functions: la clave nunca llega al
/// dispositivo. Ver firebase/functions/src/ai.ts.
class FunctionsAiGateway implements AiGateway {
  FunctionsAiGateway(this._functions);
  final FirebaseFunctions _functions;

  @override
  bool get isConfigured => true;

  Extracted<T> _x<T>(Map m, String k, T? Function(Object?) conv) {
    final f = (m[k] as Map?) ?? const {};
    return Extracted(
      conv(f['value']),
      (f['confidence'] as num?)?.toDouble() ?? 0,
    );
  }

  @override
  Future<ScanResult> scanReceipt(String receiptPath) async {
    try {
      final r = await _functions
          .httpsCallable(
            'scanReceipt',
            options: HttpsCallableOptions(timeout: const Duration(seconds: 90)),
          )
          .call<Map<String, dynamic>>({'receiptPath': receiptPath});
      final m = r.data;
      String? s(Object? v) => v as String?;
      final w = (m['warranty'] as Map?) ?? const {};
      final rp = (m['returnPolicy'] as Map?) ?? const {};
      return ScanResult(
        productName: _x(m, 'productName', s),
        brand: _x(m, 'brand', s),
        model: _x(m, 'model', s),
        price: _x(m, 'price', (v) => (v as num?)?.toDouble()),
        store: _x(m, 'store', s),
        purchaseDate: _x(
          m,
          'purchaseDate',
          (v) => DateTime.tryParse('${v ?? ''}'),
        ),
        category: ProductCategory.fromName(m['category'] as String?),
        warrantyMonths: w['printedOnReceipt'] == true
            ? (w['months'] as num?)?.toInt()
            : null,
        warrantyEvidence: w['evidenceText'] as String?,
        returnDays: rp['printedOnReceipt'] == true
            ? (rp['days'] as num?)?.toInt()
            : null,
        returnEvidence: rp['evidenceText'] as String?,
      );
    } on FirebaseFunctionsException catch (e) {
      throw AiUnavailable(e.message ?? 'No se pudo analizar el comprobante.');
    }
  }

  @override
  Future<AssistantReply> ask(
    String question, {
    String? productId,
    List<ChatTurn> history = const [],
  }) async {
    try {
      final r = await _functions
          .httpsCallable('assistant')
          .call<Map<String, dynamic>>({
            'question': question,
            'productId': productId,
            'history': [
              for (final h in history.reversed.take(10).toList().reversed)
                {'role': h.fromUser ? 'user' : 'assistant', 'text': h.text},
            ],
          });
      final data = r.data;
      return AssistantReply(
        data['answer'] as String? ?? '',
        suggestions: [
          for (final x in (data['suggestions'] as List? ?? const []))
            if (x is String && x.trim().isNotEmpty) x.trim(),
        ].take(3).toList(),
      );
    } on FirebaseFunctionsException catch (e) {
      throw AiUnavailable(e.message ?? 'El asistente no está disponible.');
    }
  }

  @override
  Future<String> draftClaim(
    String productId,
    String problem,
    ClaimRemedy remedy,
  ) async {
    try {
      final r = await _functions
          .httpsCallable('draftClaim')
          .call<Map<String, dynamic>>({
            'productId': productId,
            'problem': problem,
            'remedy': remedy.name,
          });
      return r.data['letter'] as String? ?? '';
    } on FirebaseFunctionsException catch (e) {
      throw AiUnavailable(e.message ?? 'No se pudo generar la solicitud.');
    }
  }
}

FirebaseFunctions functionsInstance() =>
    FirebaseFunctions.instanceFor(region: AppConfig.functionsRegion);
