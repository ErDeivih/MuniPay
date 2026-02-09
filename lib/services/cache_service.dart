import 'package:hive_flutter/hive_flutter.dart';
import '../utils/logger.dart';

/// **CacheService - Sistema de Caché Local con Hive**
///
/// **Objetivo:** Reducir 80-90% de lecturas Firestore repetidas
///
/// Versión simplificada que cachea datos en formato Map genérico
class CacheService {
  static const String _cacheBoxName = 'app_cache';
  static const String _metadataBoxName = 'cache_metadata';

  // TTL: 30 minutos
  static const Duration cacheDuration = Duration(minutes: 30);

  late Box<dynamic> _cacheBox;
  late Box<dynamic> _metadataBox;

  static final CacheService _instance = CacheService._internal();
  factory CacheService() => _instance;
  CacheService._internal();

  bool _initialized = false;

  /// Inicializar Hive
  Future<void> init() async {
    if (_initialized) return;

    try {
      await Hive.initFlutter();
      _cacheBox = await Hive.openBox(_cacheBoxName);
      _metadataBox = await Hive.openBox(_metadataBoxName);
      _initialized = true;
      Logger.firebase('Caché local inicializado (Hive)', 'CACHE');
    } catch (e) {
      Logger.firebase('Error al inicializar caché: $e', 'ERROR');
    }
  }

  /// Guardar datos en caché
  Future<void> cache(String key, dynamic data) async {
    try {
      await _cacheBox.put(key, data);
      await _metadataBox.put('${key}_timestamp', DateTime.now().toIso8601String());
    } catch (e) {
      Logger.firebase('Error al cachear $key: $e', 'ERROR');
    }
  }

  /// Obtener datos del caché
  T? get<T>(String key) {
    try {
      if (!_isCacheValid(key)) return null;
      return _cacheBox.get(key);
    } catch (e) {
      Logger.firebase('Error al leer caché $key: $e', 'ERROR');
      return null;
    }
  }

  /// Invalidar caché
  Future<void> invalidate(String key) async {
    await _cacheBox.delete(key);
    await _metadataBox.delete('${key}_timestamp');
  }

  /// Verificar validez
  bool _isCacheValid(String key) {
    final timestamp = _metadataBox.get('${key}_timestamp');
    if (timestamp == null) return false;

    final cachedTime = DateTime.parse(timestamp);
    return DateTime.now().difference(cachedTime) < cacheDuration;
  }

  /// Limpiar todo
  Future<void> clearAll() async {
    await _cacheBox.clear();
    await _metadataBox.clear();
    Logger.firebase('Caché limpiado', 'CACHE');
  }

  /// Stats
  Map<String, dynamic> getStats() {
    return {
      'total_cached': _cacheBox.length,
      'cache_size_kb': _cacheBox.length * 2,
    };
  }
}
