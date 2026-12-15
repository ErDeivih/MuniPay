import 'package:flutter/foundation.dart';

/// Servicio centralizado de logging
/// 
/// Reemplaza los múltiples print() en el código con un sistema
/// estructurado que solo funciona en modo debug.
/// 
/// Uso:
/// ```dart
/// Logger.debug('Iniciando proceso', 'PROCESO');
/// Logger.info('Usuario autenticado', 'AUTH');
/// Logger.warning('Límite alcanzado', 'LIMITE');
/// Logger.error('Falló conexión', error, 'NETWORK');
/// ```
class Logger {
  static const bool _enableDebugLogs = kDebugMode;
  static const bool _enableInfoLogs = kDebugMode;
  static const bool _enableWarningLogs = true; // Warnings siempre activos
  static const bool _enableErrorLogs = true; // Errores siempre activos
  
  /// Log de debugging (solo en modo debug)
  static void debug(String message, [String? tag]) {
    if (_enableDebugLogs) {
      debugPrint('🔍 [${tag ?? 'DEBUG'}] $message');
    }
  }
  
  /// Log informativo (solo en modo debug)
  static void info(String message, [String? tag]) {
    if (_enableInfoLogs) {
      debugPrint('ℹ️ [${tag ?? 'INFO'}] $message');
    }
  }
  
  /// Log de advertencia (siempre activo)
  static void warning(String message, [String? tag]) {
    if (_enableWarningLogs) {
      debugPrint('⚠️ [${tag ?? 'WARNING'}] $message');
    }
  }
  
  /// Log de error (siempre activo)
  static void error(String message, {dynamic error, StackTrace? stackTrace, String? tag}) {
    if (_enableErrorLogs) {
      debugPrint('❌ [${tag ?? 'ERROR'}] $message');
      if (error != null) {
        debugPrint('   Detalles: $error');
      }
      if (stackTrace != null) {
        debugPrint('   Stack: $stackTrace');
      }
    }
  }
  
  /// Log de operaciones de red/servidor
  static void server(String message, [String? operation]) {
    if (_enableDebugLogs) {
      debugPrint('?? [SERVER${operation != null ? ':$operation' : ''}] $message');
    }
  }
  
  /// Log de navegación
  static void navigation(String message, [String? route]) {
    if (_enableDebugLogs) {
      debugPrint('🧭 [NAV${route != null ? ':$route' : ''}] $message');
    }
  }
  
  /// Log de autenticación
  static void auth(String message) {
    if (_enableDebugLogs) {
      debugPrint('👤 [AUTH] $message');
    }
  }
  
  /// Log de operaciones de equipo
  static void team(String message) {
    if (_enableDebugLogs) {
      debugPrint('👥 [TEAM] $message');
    }
  }
  
  /// Log de transacciones (multas/pagos)
  static void transaction(String message) {
    if (_enableDebugLogs) {
      debugPrint('💰 [TRANSACTION] $message');
    }
  }
}
