import 'package:flutter/foundation.dart' show kIsWeb;

import '../models/models.dart';
import '../utils/logger.dart';
import 'api_client.dart';

class AppUserProvider {
  final String providerId;

  const AppUserProvider(this.providerId);
}

class AppUser {
  final String uid;
  final String? email;
  final bool emailVerified;
  final String? displayName;
  final String? photoURL;
  final List<AppUserProvider> providerData;

  AppUser({
    required this.uid,
    this.email,
    this.emailVerified = true,
    this.displayName,
    this.photoURL,
    this.providerData = const [AppUserProvider('password')],
  });

  factory AppUser.fromMap(Map<String, dynamic> data) {
    final providers = <AppUserProvider>[];
    final rawProviders = data['providerData'];
    if (rawProviders is List) {
      for (final item in rawProviders) {
        if (item is Map && item['providerId'] != null) {
          providers.add(AppUserProvider(item['providerId'].toString()));
        }
      }
    }
    if (providers.isEmpty) providers.add(const AppUserProvider('password'));
    return AppUser(
      uid: (data['uid'] ?? '').toString(),
      email: data['email']?.toString(),
      emailVerified: data['emailVerified'] ?? true,
      displayName: data['displayName']?.toString(),
      photoURL: data['photoURL']?.toString(),
      providerData: providers,
    );
  }
}

class AuthService {
  final ApiClient _api = ApiClient.instance;

  AppUser? _currentUser;
  UserProfile? _currentProfile;
  Function(String userId)? onProfileCreated;

  AppUser? get currentUser => _currentUser;
  UserProfile? get currentProfile => _currentProfile;
  bool get isWeb => kIsWeb;

  Future<void> restoreSession() async {
    await _api.loadToken();
    if (_api.token == null || _api.token!.isEmpty) {
      _currentUser = null;
      _currentProfile = null;
      return;
    }
    try {
      final data = await _api.get('/api/auth/me');
      _currentUser = AppUser.fromMap(Map<String, dynamic>.from(data['user']));
      _currentProfile = UserProfile.fromMap(Map<String, dynamic>.from(data['profile']));
      Logger.auth('Sesión restaurada para ${_currentUser!.email}');
    } catch (e) {
      Logger.warning('No se pudo restaurar la sesión: $e', 'AUTH');
      await _api.setToken(null);
      _currentUser = null;
      _currentProfile = null;
    }
  }

  Future<void> _applySession(Map<String, dynamic> data) async {
    final token = data['token']?.toString();
    if (token != null && token.isNotEmpty) {
      await _api.setToken(token);
    }
    _currentUser = AppUser.fromMap(Map<String, dynamic>.from(data['user']));
    _currentProfile = UserProfile.fromMap(Map<String, dynamic>.from(data['profile']));
    if (onProfileCreated != null) {
      await onProfileCreated!(_currentUser!.uid);
    }
  }

  Future<void> signUp({
    required String email,
    required String password,
    required String nombre,
    required String apellido,
    String? usuario,
  }) async {
    final data = await _api.post('/api/auth/register', {
      'email': email,
      'password': password,
      'nombre': nombre,
      'apellido': apellido,
      'usuario': usuario,
    });
    await _applySession(Map<String, dynamic>.from(data));
  }

  Future<void> signIn({
    required String email,
    required String password,
  }) async {
    final data = await _api.post('/api/auth/login', {
      'email': email,
      'password': password,
    });
    await _applySession(Map<String, dynamic>.from(data));
  }

  Future<void> signOut() async {
    try {
      await _api.post('/api/auth/logout');
    } catch (_) {
      // Si la sesión ya caducó en el servidor, cerramos igualmente en local.
    }
    await _api.setToken(null);
    _currentUser = null;
    _currentProfile = null;
  }

  Future<String> signInWithGoogle() async {
    throw Exception('El inicio de sesión con Google no está disponible en la instalación autoalojada. Usa correo y contraseña.');
  }

  Future<void> resetPassword(String email) async {
    throw Exception(
      'Esta instalación no envía correos. Pide a quien administra el servidor que restablezca tu contraseña.',
    );
  }

  Future<UserProfile?> getUserProfile(String userId) async {
    try {
      final data = await _api.get('/api/auth/me');
      final profile = UserProfile.fromMap(Map<String, dynamic>.from(data['profile']));
      _currentProfile = profile;
      return profile;
    } catch (e) {
      Logger.error('Error obteniendo perfil', error: e, tag: 'AUTH');
      return null;
    }
  }

  Future<void> updateProfile({
    required String userId,
    required String nombre,
    required String apellido,
    String? usuario,
  }) async {
    final data = await _api.patch('/api/auth/profile', {
      'nombre': nombre,
      'apellido': apellido,
      'usuario': usuario,
    });
    _currentProfile = UserProfile.fromMap(Map<String, dynamic>.from(data['profile']));
    _currentUser = AppUser.fromMap(Map<String, dynamic>.from(data['user']));
  }
}
