import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/auth_service.dart';
import '../utils/logger.dart';

class AuthProvider with ChangeNotifier {
  final AuthService _authService = AuthService();

  AppUser? _user;
  UserProfile? _userProfile;
  bool _isLoading = true;

  AppUser? get user => _user;
  UserProfile? get userProfile => _userProfile;
  bool get isLoading => _isLoading;
  bool get isAuthenticated => _user != null;
  bool get isEmailVerified => _user?.emailVerified ?? false;

  AuthProvider() {
    _authService.onProfileCreated = (String userId) async {
      await _loadUserProfile(userId);
    };
    _initAuth();
  }

  Future<void> _initAuth() async {
    try {
      await _authService.restoreSession();
      _user = _authService.currentUser;
      if (_user != null) {
        _userProfile = _authService.currentProfile ?? await _loadUserProfile(_user!.uid);
      } else {
        _userProfile = null;
      }
    } catch (e) {
      Logger.error('Error iniciando sesión', error: e, tag: 'AUTH');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<UserProfile?> _loadUserProfile(String userId) async {
    try {
      final profile = await _authService.getUserProfile(userId);
      _userProfile = profile;
      notifyListeners();
      return profile;
    } catch (e) {
      Logger.error('Error cargando perfil', error: e, tag: 'AUTH');
      return null;
    }
  }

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
    await _authService.signUp(
      email: email,
      password: password,
      nombre: nombre,
      apellido: apellido,
      usuario: usuario,
    );
    _user = _authService.currentUser;
    _userProfile = _authService.currentProfile;
    _isLoading = false;
    notifyListeners();
  }

  Future<void> signIn({
    required String email,
    required String password,
  }) async {
    await _authService.signIn(email: email, password: password);
    _user = _authService.currentUser;
    _userProfile = _authService.currentProfile;
    _isLoading = false;
    notifyListeners();
  }

  Future<void> signInWithGoogle() async {
    await _authService.signInWithGoogle();
  }

  Future<void> signOut() async {
    await _authService.signOut();
    _user = null;
    _userProfile = null;
    notifyListeners();
  }

  Future<void> resetPassword(String email) async {
    await _authService.resetPassword(email);
  }

  Future<void> updateProfile({
    required String nombre,
    required String apellido,
    String? usuario,
  }) async {
    if (_user == null) return;
    await _authService.updateProfile(
      userId: _user!.uid,
      nombre: nombre,
      apellido: apellido,
      usuario: usuario,
    );
    _user = _authService.currentUser;
    _userProfile = _authService.currentProfile;
    notifyListeners();
  }

  List<String> getLinkedProviders() {
    if (_user == null) return [];
    return _user!.providerData.map((p) => p.providerId).toList();
  }

  bool isProviderLinked(String providerId) {
    return getLinkedProviders().contains(providerId);
  }
}
