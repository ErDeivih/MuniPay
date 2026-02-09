import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import '../models/models.dart';
import '../services/auth_service.dart';
import '../utils/logger.dart';

class AuthProvider with ChangeNotifier {
  final AuthService _authService = AuthService();
  
  User? _user;
  UserProfile? _userProfile;
  bool _isLoading = true;

  User? get user => _user;
  UserProfile? get userProfile => _userProfile;
  bool get isLoading => _isLoading;
  bool get isAuthenticated => _user != null;
  bool get isEmailVerified => _user?.emailVerified ?? false;

  AuthProvider() {
    // Configurar callback ANTES de initAuth
    _authService.onProfileCreated = (String userId) async {
      Logger.auth('📞 Callback recibido - Cargando perfil inmediatamente: $userId');
      await _loadUserProfile(userId);
      _isLoading = false;
      notifyListeners();
      Logger.auth('✅ Perfil cargado vía callback');
    };
    
    _initAuth();
  }

  void _initAuth() async {
    // Obtener el usuario actual inmediatamente
    _user = _authService.currentUser;
    if (_user != null) {
      Logger.auth('Usuario ya autenticado: ${_user!.uid}');
      Logger.debug('Email verificado: ${_user!.emailVerified}', 'AUTH');
      _loadUserProfile(_user!.uid);
    } else {
      // Si no hay usuario actual, marcar como no cargando
      _isLoading = false;
      notifyListeners();
    }
    
    // Escuchar cambios de autenticación
    _authService.authStateChanges.listen((User? user) async {
      Logger.auth('🔔 Cambio de estado de auth - Usuario: ${user?.uid ?? "null"}');
      Logger.auth('   Email: ${user?.email ?? "ninguno"}');
      Logger.auth('   Provider: ${user?.providerData.map((p) => p.providerId).join(", ") ?? "ninguno"}');
      
      _user = user;
      if (user != null) {
        // Solo cargar perfil si no fue cargado por el callback
        if (_userProfile == null || _userProfile!.id != user.uid) {
          Logger.auth('🔄 Cargando perfil vía authStateChanges');
          await _loadUserProfile(user.uid);
        } else {
          Logger.auth('✓ Perfil ya cargado (vía callback), omitiendo carga duplicada');
        }
      } else {
        _userProfile = null;
      }
      _isLoading = false;
      notifyListeners();
    });
  }

  Future<void> _loadUserProfile(String userId) async {
    try {
      Logger.auth('Cargando perfil para: $userId');
      _userProfile = await _authService.getUserProfile(userId);
      Logger.auth('Perfil cargado: ${_userProfile?.nombreCompleto}');
      notifyListeners();
    } catch (e) {
      Logger.error('Error cargando perfil', error: e, tag: 'AUTH');
      debugPrint('Error loading user profile: $e');
    }
  }

  // Recargar perfil del usuario actual (público para uso externo)
  Future<void> reloadUserProfile() async {
    if (_user != null) {
      await _loadUserProfile(_user!.uid);
    }
  }

  Future<void> signUp({
    required String email,
    required String password,
    required String nombre,
    required String apellido,
    String? usuario,
  }) async {
    try {
      await _authService.signUp(
        email: email,
        password: password,
        nombre: nombre,
        apellido: apellido,
        usuario: usuario,
      );
    } catch (e) {
      rethrow;
    }
  }

  Future<void> signIn({
    required String email,
    required String password,
  }) async {
    try {
      await _authService.signIn(email: email, password: password);
    } catch (e) {
      rethrow;
    }
  }

  Future<void> signInWithGoogle() async {
    try {
      await _authService.signInWithGoogle();
    } catch (e) {
      rethrow;
    }
  }

  Future<void> signOut() async {
    try {
      await _authService.signOut();
    } catch (e) {
      rethrow;
    }
  }

  Future<void> resetPassword(String email) async {
    try {
      await _authService.resetPassword(email);
    } catch (e) {
      rethrow;
    }
  }

  Future<void> updateProfile({
    required String nombre,
    required String apellido,
    String? usuario,
  }) async {
    if (_user == null) return;
    
    try {
      await _authService.updateProfile(
        userId: _user!.uid,
        nombre: nombre,
        apellido: apellido,
        usuario: usuario,
      );
      await _loadUserProfile(_user!.uid);
    } catch (e) {
      rethrow;
    }
  }

  // ========== ACCOUNT LINKING ==========

  /// Obtener métodos de autenticación para un email
  Future<List<String>> getSignInMethodsForEmail(String email) async {
    try {
      return await _authService.getSignInMethodsForEmail(email);
    } catch (e) {
      rethrow;
    }
  }

  /// Vincular Email/Password a cuenta actual
  Future<void> linkEmailPassword(String email, String password) async {
    try {
      await _authService.linkEmailPassword(email, password);
      // Actualizar el usuario después de vincular
      _user = _authService.currentUser;
      notifyListeners();
    } catch (e) {
      rethrow;
    }
  }

  /// Vincular Google a cuenta actual
  Future<void> linkGoogleAccount() async {
    try {
      await _authService.linkGoogleAccount();
      // Actualizar el usuario después de vincular
      _user = _authService.currentUser;
      notifyListeners();
    } catch (e) {
      rethrow;
    }
  }

  /// Desvincular un provider
  Future<void> unlinkProvider(String providerId) async {
    try {
      await _authService.unlinkProvider(providerId);
      // Actualizar el usuario después de desvincular
      _user = _authService.currentUser;
      notifyListeners();
    } catch (e) {
      rethrow;
    }
  }

  /// Obtener lista de providers vinculados
  List<String> getLinkedProviders() {
    if (_user == null) return [];
    return _user!.providerData.map((p) => p.providerId).toList();
  }

  /// Verificar si un provider específico está vinculado
  bool isProviderLinked(String providerId) {
    return getLinkedProviders().contains(providerId);
  }
}
