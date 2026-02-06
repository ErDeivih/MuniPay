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
    _initAuth();
    _checkRedirectResult();
  }

  // Verificar resultado del redirect de Google en Web
  Future<void> _checkRedirectResult() async {
    if (kIsWeb) {
      try {
        final result = await _authService.getRedirectResult();
        if (result?.user != null) {
          Logger.auth('Usuario autenticado desde redirect: ${result!.user!.uid}');
        }
      } catch (e) {
        Logger.error('Error verificando redirect result', error: e, tag: 'AUTH');
      }
    }
  }

  void _initAuth() {
    // Obtener el usuario actual inmediatamente
    _user = _authService.currentUser;
    if (_user != null) {
      Logger.auth('Usuario ya autenticado: ${_user!.uid}');
      Logger.debug('Email verificado: ${_user!.emailVerified}', 'AUTH');
      _loadUserProfile(_user!.uid);
    }
    
    // Escuchar cambios de autenticación
    _authService.authStateChanges.listen((User? user) async {
      Logger.auth('Cambio de estado de auth - Usuario: ${user?.uid}');
      
      _user = user;
      if (user != null) {
        await _loadUserProfile(user.uid);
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
}
