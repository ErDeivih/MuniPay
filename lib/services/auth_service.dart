import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import '../models/models.dart';
import '../utils/logger.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final GoogleSignIn _googleSignIn = GoogleSignIn();
  
  // Callback para notificar cuando se crea un nuevo perfil
  Function(String userId)? onProfileCreated;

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
    await Future.wait([
      _auth.signOut(),
      _googleSignIn.signOut(),
    ]);
  }

  // ========== ACCOUNT LINKING ==========

  /// Obtener métodos de autenticación para un email
  Future<List<String>> getSignInMethodsForEmail(String email) async {
    try {
      return await _auth.fetchSignInMethodsForEmail(email);
    } catch (e) {
      Logger.error('Error obteniendo métodos de login', error: e, tag: 'AUTH');
      rethrow;
    }
  }

  /// Vincular Email/Password a cuenta actual
  Future<void> linkEmailPassword(String email, String password) async {
    try {
      final currentUser = _auth.currentUser;
      if (currentUser == null) {
        throw 'No hay usuario autenticado';
      }

      // Crear credencial de Email/Password
      final credential = EmailAuthProvider.credential(
        email: email,
        password: password,
      );

      // Vincular con cuenta actual
      await currentUser.linkWithCredential(credential);
      Logger.auth('✅ Email/Password vinculado exitosamente');
    } on FirebaseAuthException catch (e) {
      if (e.code == 'provider-already-linked') {
        throw 'Email/Password ya está vinculado a esta cuenta';
      } else if (e.code == 'email-already-in-use') {
        throw 'Este email ya está en uso por otra cuenta';
      } else if (e.code == 'credential-already-in-use') {
        throw 'Estas credenciales ya están en uso';
      }
      Logger.error('Error vinculando Email/Password', error: e, tag: 'AUTH');
      rethrow;
    }
  }

  /// Vincular Google a cuenta actual
  Future<void> linkGoogleAccount() async {
    try {
      final currentUser = _auth.currentUser;
      if (currentUser == null) {
        throw 'No hay usuario autenticado';
      }

      if (kIsWeb) {
        // En Web, usar popup
        GoogleAuthProvider googleProvider = GoogleAuthProvider();
        await currentUser.linkWithPopup(googleProvider);
      } else {
        // En móvil, usar google_sign_in
        final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();
        if (googleUser == null) {
          throw 'Inicio de sesión con Google cancelado';
        }

        final GoogleSignInAuthentication googleAuth = 
            await googleUser.authentication;
        
        final credential = GoogleAuthProvider.credential(
          accessToken: googleAuth.accessToken,
          idToken: googleAuth.idToken,
        );

        await currentUser.linkWithCredential(credential);
      }
      
      Logger.auth('✅ Google vinculado exitosamente');
    } on FirebaseAuthException catch (e) {
      if (e.code == 'provider-already-linked') {
        throw 'Google ya está vinculado a esta cuenta';
      } else if (e.code == 'credential-already-in-use') {
        throw 'Esta cuenta de Google ya está en uso';
      }
      Logger.error('Error vinculando Google', error: e, tag: 'AUTH');
      rethrow;
    }
  }

  /// Desvincular un provider
  Future<void> unlinkProvider(String providerId) async {
    try {
      final user = _auth.currentUser;
      if (user == null) {
        throw 'No hay usuario autenticado';
      }
      
      // No permitir desvincular el ÚNICO método
      if (user.providerData.length <= 1) {
        throw 'Debes mantener al menos un método de inicio de sesión';
      }
      
      await user.unlink(providerId);
      Logger.auth('✅ Provider $providerId desvinculado');
    } catch (e) {
      Logger.error('Error desvinculando provider', error: e, tag: 'AUTH');
      rethrow;
    }
  }

  // Inicio de sesión con Google
  Future<UserCredential?> signInWithGoogle() async {
    try {
      Logger.auth('Iniciando Google Sign-In...');
      
      if (kIsWeb) {
        // En Web, usar popup (los warnings de COOP son solo advertencias)
        Logger.auth('🌐 Plataforma Web detectada, usando popup de Firebase');
        GoogleAuthProvider googleProvider = GoogleAuthProvider();
        googleProvider.setCustomParameters({'prompt': 'select_account'});
        
        Logger.auth('🔓 Abriendo popup de Google...');
        final userCredential = await _auth.signInWithPopup(googleProvider);
        
        Logger.auth('✅ Popup cerrado - Usuario: ${userCredential.user?.uid}');
        Logger.auth('📧 Email: ${userCredential.user?.email}');
        Logger.auth('🆔 Display Name: ${userCredential.user?.displayName}');
        
        if (userCredential.user != null) {
          await _createProfileIfNeeded(userCredential);
          Logger.auth('🎉 Perfil verificado/creado correctamente');
          
          // Esperar un poco más para asegurar que todo está sincronizado
          await Future.delayed(const Duration(milliseconds: 500));
        }
        
        return userCredential;
      } else {
        // En móvil, usar google_sign_in
        Logger.auth('Plataforma móvil detectada, usando google_sign_in');
        
        final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();
        
        if (googleUser == null) {
          Logger.auth('Usuario canceló Google Sign-In');
          return null;
        }

        Logger.auth('Usuario de Google obtenido: ${googleUser.email}');

        final GoogleSignInAuthentication googleAuth = await googleUser.authentication;

        Logger.auth('Autenticación de Google completada');

        final credential = GoogleAuthProvider.credential(
          accessToken: googleAuth.accessToken,
          idToken: googleAuth.idToken,
        );

        final userCredential = await _auth.signInWithCredential(credential);
        
        Logger.auth('Usuario autenticado en Firebase: ${userCredential.user?.uid}');

        await _createProfileIfNeeded(userCredential);
        return userCredential;
      }
    } catch (e) {
      Logger.error('Error en Google Sign-In', error: e, tag: 'AUTH');
      rethrow;
    }
  }

  // Verificar y crear perfil si es necesario
  Future<void> _createProfileIfNeeded(UserCredential userCredential) async {
    final uid = userCredential.user!.uid;
    final userDoc = await _firestore.collection('users').doc(uid).get();
    
    if (!userDoc.exists) {
      Logger.auth('Creando perfil para nuevo usuario de Google: $uid');
      final displayName = userCredential.user?.displayName ?? '';
      final displayNameParts = displayName.split(' ');
      await _firestore.collection('users').doc(uid).set({
        'nombre': displayNameParts.isNotEmpty ? displayNameParts[0] : '',
        'apellido': displayNameParts.length > 1 ? displayNameParts.sublist(1).join(' ') : '',
        'email': userCredential.user?.email ?? '',
        'usuario': null,
        'photoURL': userCredential.user?.photoURL, // Guardar foto de Google
        'createdAt': FieldValue.serverTimestamp(),
        'authProvider': 'google',
      });
      Logger.auth('✅ Perfil creado en Firestore');
      
      // Esperar un momento para que Firestore procese el timestamp del servidor
      await Future.delayed(const Duration(milliseconds: 800));
      
      // Verificar que el perfil esté disponible
      int retries = 0;
      while (retries < 8) {
        final checkDoc = await _firestore.collection('users').doc(uid).get();
        if (checkDoc.exists && checkDoc.data()?['createdAt'] != null) {
          Logger.auth('✅ Perfil confirmado con createdAt');
          
          // CRÍTICO: Notificar al AuthProvider para que cargue el perfil AHORA
          if (onProfileCreated != null) {
            Logger.auth('🔔 Llamando callback onProfileCreated');
            await onProfileCreated!(uid);
          }
          break;
        }
        Logger.auth('⏳ Esperando createdAt... intento ${retries + 1}/8');
        await Future.delayed(const Duration(milliseconds: 400));
        retries++;
      }
      
      // Forzar un refresh del token
      await _auth.currentUser?.reload();
      Logger.auth('🔄 Token refrescado');
    } else {
      // Actualizar foto de Google en cada login (por si cambió)
      final data = userDoc.data() as Map<String, dynamic>?;
      final currentPhotoURL = data?['photoURL'];
      final newPhotoURL = userCredential.user?.photoURL;
      
      if (newPhotoURL != null && currentPhotoURL != newPhotoURL) {
        Logger.auth('Actualizando foto de perfil desde Google: $newPhotoURL');
        await _firestore.collection('users').doc(userCredential.user!.uid).update({
          'photoURL': newPhotoURL,
        });
      } else if (newPhotoURL != null) {
        Logger.auth('Foto de Google ya está actualizada');
      }
    }
  }

  // Obtener resultado del redirect (para Web)
  Future<void> checkAndHandleRedirect() async {
    if (!kIsWeb) return;
    
    try {
      Logger.auth('Verificando resultado de redirect...');
      final result = await _auth.getRedirectResult();
      
      if (result.user != null) {
        Logger.auth('✅ Usuario autenticado desde redirect: ${result.user?.uid}');
        Logger.auth('Email: ${result.user?.email}');
        await _createProfileIfNeeded(result);
      } else {
        Logger.auth('No hay resultado de redirect pendiente');
      }
    } catch (e) {
      Logger.error('Error obteniendo resultado de redirect', error: e, tag: 'AUTH');
    }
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
