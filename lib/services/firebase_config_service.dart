import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Configuración de Firebase que cada usuario aporta de SU proyecto.
///
/// Son datos públicos de cliente (no son secretos): lo que protege los
/// datos son las reglas de seguridad desplegadas en ese proyecto.
class UserFirebaseConfig {
  final String apiKey;
  final String appId;
  final String messagingSenderId;
  final String projectId;
  final String? authDomain;
  final String? storageBucket;
  final String? iosBundleId;

  /// Paquete Android del que venía un `google-services.json`, si aplica.
  /// Sirve para avisar si no coincide con el paquete de esta APK.
  final String? androidPackageName;

  const UserFirebaseConfig({
    required this.apiKey,
    required this.appId,
    required this.messagingSenderId,
    required this.projectId,
    this.authDomain,
    this.storageBucket,
    this.iosBundleId,
    this.androidPackageName,
  });

  /// Rellena el dominio de autenticación y el bucket de Storage con los
  /// valores habituales si el usuario no los ha indicado.
  UserFirebaseConfig normalized() {
    final domain = (authDomain == null || authDomain!.trim().isEmpty)
        ? '$projectId.firebaseapp.com'
        : authDomain!.trim();
    final bucket = (storageBucket == null || storageBucket!.trim().isEmpty)
        ? '$projectId.firebasestorage.app'
        : storageBucket!.trim();
    return UserFirebaseConfig(
      apiKey: apiKey.trim(),
      appId: appId.trim(),
      messagingSenderId: messagingSenderId.trim(),
      projectId: projectId.trim(),
      authDomain: domain,
      storageBucket: bucket,
      iosBundleId: iosBundleId,
      androidPackageName: androidPackageName,
    );
  }

  FirebaseOptions toFirebaseOptions() {
    final n = normalized();
    return FirebaseOptions(
      apiKey: n.apiKey,
      appId: n.appId,
      messagingSenderId: n.messagingSenderId,
      projectId: n.projectId,
      authDomain: n.authDomain,
      storageBucket: n.storageBucket,
      iosBundleId: n.iosBundleId,
    );
  }

  Map<String, dynamic> toJson() => {
        'apiKey': apiKey,
        'appId': appId,
        'messagingSenderId': messagingSenderId,
        'projectId': projectId,
        'authDomain': authDomain,
        'storageBucket': storageBucket,
        'iosBundleId': iosBundleId,
        'androidPackageName': androidPackageName,
      };

  factory UserFirebaseConfig.fromJson(Map<String, dynamic> json) {
    String campo(String key) => (json[key] ?? '').toString().trim();
    String? campoOpcional(String key) {
      final v = campo(key);
      return v.isEmpty ? null : v;
    }

    return UserFirebaseConfig(
      apiKey: campo('apiKey'),
      appId: campo('appId'),
      messagingSenderId: campo('messagingSenderId'),
      projectId: campo('projectId'),
      authDomain: campoOpcional('authDomain'),
      storageBucket: campoOpcional('storageBucket'),
      iosBundleId: campoOpcional('iosBundleId'),
      androidPackageName: campoOpcional('androidPackageName'),
    );
  }
}

/// Paquete Android de esta app. Debe coincidir con `applicationId` en
/// `android/app/build.gradle.kts`.
const String kMunipayAndroidPackage = 'com.multas.app';

final RegExp _appIdPattern =
    RegExp(r'^1:\d+:(web|android|ios):[0-9a-fA-F]+$');
final RegExp _projectIdPattern = RegExp(r'^[a-z][a-z0-9-]{4,28}[a-z0-9]$');

/// Errores en español, listos para mostrar al usuario. Vacío = válido.
List<String> validateUserFirebaseConfig(UserFirebaseConfig config) {
  final errores = <String>[];
  final c = config.normalized();

  if (c.apiKey.isEmpty) {
    errores.add('Falta la clave de API (apiKey).');
  } else if (c.apiKey.contains(RegExp(r'\s'))) {
    errores.add('La clave de API contiene espacios: pégala tal cual, sin saltos de línea.');
  }
  if (c.messagingSenderId.isEmpty) {
    errores.add('Falta el número de proyecto (messagingSenderId).');
  } else if (!RegExp(r'^\d+$').hasMatch(c.messagingSenderId)) {
    errores.add('El número de proyecto debe contener solo dígitos.');
  }
  if (c.projectId.isEmpty) {
    errores.add('Falta el ID del proyecto (projectId).');
  } else if (!_projectIdPattern.hasMatch(c.projectId)) {
    errores.add(
        'El ID del proyecto «${c.projectId}» no tiene un formato válido (minúsculas, dígitos y guiones).');
  }
  if (c.appId.isEmpty) {
    errores.add('Falta el identificador de la app (appId).');
  } else if (!_appIdPattern.hasMatch(c.appId)) {
    errores.add(
        'El identificador de la app (appId) no tiene el formato esperado: 1:<número>:web|android|ios:<código>.');
  } else if (c.messagingSenderId.isNotEmpty && !c.appId.startsWith('1:${c.messagingSenderId}:')) {
    errores.add(
        'El número de proyecto no coincide con el appId: pertenecen a proyectos distintos.');
  }
  return errores;
}

String _stringField(Map<dynamic, dynamic> map, String key) =>
    (map[key] ?? '').toString().trim();

/// Acepta el texto pegado o el contenido de un archivo y devuelve la
/// configuración. Soporta:
/// - la configuración web de Firebase (JSON con apiKey, appId, …),
/// - un `google-services.json` de Android (elige el cliente cuyo paquete
///   sea [expectedAndroidPackage], o el primero si no hay ninguno),
/// - un fragmento Dart tipo `FirebaseOptions(apiKey: '…', …)`.
/// Lanza [FormatException] con un mensaje en español si no reconoce el texto.
UserFirebaseConfig parseFirebaseConfigJson(
  String raw, {
  String expectedAndroidPackage = kMunipayAndroidPackage,
}) {
  final texto = raw.trim();
  if (texto.isEmpty) {
    throw const FormatException('Pega primero la configuración de tu proyecto Firebase.');
  }

  final decoded = _tryDecodeJson(texto);
  if (decoded is Map) {
    if (decoded.containsKey('project_info')) {
      return _fromGoogleServicesJson(decoded, expectedAndroidPackage);
    }
    return _fromWebJson(decoded);
  }

  // Último recurso: fragmento Dart de FirebaseOptions pegado a mano.
  final desdeDart = _fromDartSnippet(texto);
  if (desdeDart != null) return desdeDart;

  throw const FormatException(
      'No he reconocido ese texto como configuración de Firebase. '
      'Pega el JSON de la app web o el archivo google-services.json de tu proyecto.');
}

Object? _tryDecodeJson(String texto) {
  try {
    return jsonDecode(texto);
  } catch (_) {
    // A veces se pega con texto antes o después (p. ej. desde la consola).
    final inicio = texto.indexOf('{');
    final fin = texto.lastIndexOf('}');
    if (inicio >= 0 && fin > inicio) {
      try {
        return jsonDecode(texto.substring(inicio, fin + 1));
      } catch (_) {
        return null;
      }
    }
    return null;
  }
}

UserFirebaseConfig _fromWebJson(Map<dynamic, dynamic> json) {
  String? opcional(String key) {
    final v = _stringField(json, key);
    return v.isEmpty ? null : v;
  }

  return UserFirebaseConfig(
    apiKey: _stringField(json, 'apiKey'),
    appId: _stringField(json, 'appId'),
    messagingSenderId: _stringField(json, 'messagingSenderId'),
    projectId: _stringField(json, 'projectId'),
    authDomain: opcional('authDomain'),
    storageBucket: opcional('storageBucket'),
    iosBundleId: opcional('iosBundleId'),
  ).normalized();
}

UserFirebaseConfig _fromGoogleServicesJson(
  Map<dynamic, dynamic> json,
  String expectedAndroidPackage,
) {
  final projectInfo = json['project_info'];
  final clients = json['client'];
  if (projectInfo is! Map || clients is! List || clients.isEmpty) {
    throw const FormatException(
        'Ese google-services.json está incompleto: no encuentro los datos del proyecto.');
  }

  Map<dynamic, dynamic>? elegido;
  for (final cliente in clients) {
    if (cliente is! Map) continue;
    final info = cliente['client_info'];
    if (info is! Map) continue;
    final androidInfo = info['android_client_info'];
    final paquete = androidInfo is Map ? _stringField(androidInfo, 'package_name') : '';
    if (paquete == expectedAndroidPackage) {
      elegido = cliente;
      break;
    }
    elegido ??= cliente;
  }
  if (elegido == null) {
    throw const FormatException(
        'Ese google-services.json está incompleto: no encuentro ninguna app Android.');
  }

  final info = elegido['client_info'] as Map;
  final androidInfo = info['android_client_info'];
  final apiKeys = elegido['api_key'];
  final apiKey = (apiKeys is List && apiKeys.isNotEmpty && apiKeys.first is Map)
      ? _stringField(apiKeys.first as Map, 'current_key')
      : '';

  return UserFirebaseConfig(
    apiKey: apiKey,
    appId: _stringField(info, 'mobilesdk_app_id'),
    messagingSenderId: _stringField(projectInfo, 'project_number'),
    projectId: _stringField(projectInfo, 'project_id'),
    storageBucket: _stringField(projectInfo, 'storage_bucket').isEmpty
        ? null
        : _stringField(projectInfo, 'storage_bucket'),
    androidPackageName:
        androidInfo is Map ? _stringField(androidInfo, 'package_name') : null,
  ).normalized();
}

UserFirebaseConfig? _fromDartSnippet(String texto) {
  String? campo(String nombre) {
    final m = RegExp("$nombre\\s*:\\s*'([^']+)'").firstMatch(texto) ??
        RegExp('$nombre\\s*:\\s*"([^"]+)"').firstMatch(texto);
    return m?.group(1)?.trim();
  }

  final apiKey = campo('apiKey');
  final appId = campo('appId');
  if (apiKey == null || appId == null) return null;
  return UserFirebaseConfig(
    apiKey: apiKey,
    appId: appId,
    messagingSenderId: campo('messagingSenderId') ?? '',
    projectId: campo('projectId') ?? '',
    authDomain: campo('authDomain'),
    storageBucket: campo('storageBucket'),
    iosBundleId: campo('iosBundleId'),
  ).normalized();
}

/// Guarda local de la configuración elegida por el usuario (solo en este
/// dispositivo; no viaja a ningún servidor).
class FirebaseConfigStorage {
  static const String _key = 'user_firebase_config_v1';

  static Future<UserFirebaseConfig?> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null || raw.trim().isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      final config = UserFirebaseConfig.fromJson(decoded.cast<String, dynamic>());
      if (validateUserFirebaseConfig(config).isNotEmpty) return null;
      return config.normalized();
    } catch (_) {
      return null;
    }
  }

  static Future<void> save(UserFirebaseConfig config) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(config.normalized().toJson()));
  }

  static Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
  }
}

/// Estado en ejecución de la conexión con Firebase.
///
/// La app solo puede tener UNA app Firebase por defecto a la vez, así que
/// cambiar de proyecto en caliente pasa por borrar la app actual
/// (`FirebaseApp.delete()`) y crearla de nuevo. Los proveedores de la raíz
/// escuchan [revisionNotifier] y se recrean tras el cambio.
class FirebaseConfigService {
  static final ValueNotifier<int> revisionNotifier = ValueNotifier<int>(0);
  static bool _ready = false;

  static bool get isReady => _ready;

  /// Marca el estado antes del primer `runApp` (sin disparar reconstrucción).
  static void setReady(bool value) => _ready = value;

  static Future<void> initializeWith(UserFirebaseConfig config) async {
    await Firebase.initializeApp(options: config.toFirebaseOptions());
    _ready = true;
    revisionNotifier.value++;
  }

  /// Cambia de proyecto: cierra sesión, borra la app anterior y crea la nueva.
  static Future<void> replaceWith(UserFirebaseConfig config) async {
    await _signOutIfPossible();
    await _deleteCurrentAppIfPossible();
    _ready = false;
    await Firebase.initializeApp(options: config.toFirebaseOptions());
    _ready = true;
    revisionNotifier.value++;
  }

  /// Desconecta el dispositivo: borra la configuración guardada y la app.
  /// Al reconstruirse la raíz, la app vuelve a pedir una conexión.
  static Future<void> disconnect() async {
    await FirebaseConfigStorage.clear();
    await _signOutIfPossible();
    await _deleteCurrentAppIfPossible();
    _ready = false;
    revisionNotifier.value++;
  }

  static Future<void> _signOutIfPossible() async {
    if (!_ready) return;
    try {
      await FirebaseAuth.instance.signOut();
    } catch (_) {
      // Sin sesión o app ya borrada: nada que cerrar.
    }
  }

  static Future<void> _deleteCurrentAppIfPossible() async {
    if (!_ready) return;
    try {
      await Firebase.app().delete();
    } catch (_) {
      // Si no se puede borrar (versiones antiguas), el cambio de proyecto
      // necesitará reiniciar la app por completo; el arranque lo gestiona.
    }
  }
}
