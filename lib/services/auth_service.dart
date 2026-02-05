import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/models.dart';
import '../utils/logger.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Stream de cambios de autenticación
  Stream<User?> get authStateChanges => _auth.authStateChanges();
  
  // Usuario actual
  User? get currentUser => _auth.currentUser;

  // Registro de nuevo usuario
  Future<UserCredential> signUp({
    required String email,
    required String password,
    required String nombre,
    required String apellido,
    String? usuario,
  }) async {
    try {
      // Crear usuario en Firebase Auth
      UserCredential userCredential = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      // Crear perfil en Firestore
      await _firestore.collection('users').doc(userCredential.user!.uid).set({
        'nombre': nombre,
        'apellido': apellido,
        'email': email,
        'usuario': usuario,
        'createdAt': FieldValue.serverTimestamp(),
      });

      // Enviar verificación de email
      await userCredential.user!.sendEmailVerification();

      return userCredential;
    } catch (e) {
      rethrow;
    }
  }

  // Inicio de sesión
  Future<UserCredential> signIn({
    required String email,
    required String password,
  }) async {
    try {
      return await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
    } catch (e) {
      rethrow;
    }
  }

  // Cerrar sesión
  Future<void> signOut() async {
    await _auth.signOut();
  }

  // Recuperar contraseña
  Future<void> resetPassword(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email);
    } catch (e) {
      rethrow;
    }
  }

  // Obtener perfil del usuario
  Future<UserProfile?> getUserProfile(String userId) async {
    try {
      Logger.auth('Obteniendo perfil para: $userId');
      Logger.debug('Ruta: users/$userId', 'AUTH');
      
      DocumentSnapshot doc = await _firestore.collection('users').doc(userId).get();
      
      Logger.debug('Documento existe: ${doc.exists}', 'AUTH');
      
      if (!doc.exists) {
        Logger.debug('Reintentando consulta desde servidor...', 'AUTH');
        // Segundo intento con GetOptions
        DocumentSnapshot retryDoc = await _firestore.collection('users').doc(userId).get(
          const GetOptions(source: Source.server)
        );
        Logger.debug('Segundo intento - Existe: ${retryDoc.exists}', 'AUTH');
        if (retryDoc.exists) {
          doc = retryDoc;
        }
      }
      
      if (doc.exists) {
        final data = doc.data() as Map<String, dynamic>?;
        if (data == null) {
          Logger.warning('Documento existe pero data es null', 'AUTH');
          return null;
        }
        
        final profile = UserProfile.fromFirestore(doc);
        Logger.auth('Perfil cargado: ${profile.nombreCompleto}');
        return profile;
      }
      
      Logger.warning('No se encontró perfil para: $userId', 'AUTH');
      return null;
    } catch (e) {
      Logger.error('Error obteniendo perfil', error: e, tag: 'AUTH');
      rethrow;
    }
  }

  // Actualizar perfil
  Future<void> updateProfile({
    required String userId,
    required String nombre,
    required String apellido,
    String? usuario,
  }) async {
    try {
      await _firestore.collection('users').doc(userId).update({
        'nombre': nombre,
        'apellido': apellido,
        'usuario': usuario,
      });
    } catch (e) {
      rethrow;
    }
  }
}
