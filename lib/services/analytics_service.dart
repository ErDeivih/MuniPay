import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_performance/firebase_performance.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import '../utils/logger.dart';

/// Servicio centralizado para Firebase Analytics y Performance Monitoring
/// 
/// **Dónde ver las métricas:**
/// 1. Firebase Console: https://console.firebase.google.com/project/multas-c2fed
/// 2. Analytics → Events (eventos en tiempo real)
/// 3. Analytics → Dashboard (resumen últimos 30 días)
/// 4. Performance → Dashboard (tiempos de carga, queries lentas)
/// 
/// **Métricas clave a vigilar:**
/// - Firestore Reads: Cuántos documentos lees (COSTO)
/// - Screen Views: Qué pantallas son más usadas
/// - Custom Events: Acciones específicas (crear multa, pago, etc)
/// - Performance: Tiempo de carga de pantallas
class AnalyticsService {
  static final FirebaseAnalytics _analytics = FirebaseAnalytics.instance;
  static final FirebasePerformance _performance = FirebasePerformance.instance;

  // Helper para evitar errores en web
  static Future<void> _safeLogEvent(Future<void> Function() logFunction) async {
    if (kIsWeb) {
      // En web, Analytics puede fallar - ignorar errores silenciosamente
      try {
        await logFunction().catchError((e) => null);
      } catch (e) {
        // Ignorar completamente en web
      }
    } else {
      try {
        await logFunction();
      } catch (e) {
        Logger.debug('Analytics error (no crítico): $e', 'ANALYTICS');
      }
    }
  }

  // ==================== SCREEN TRACKING ====================

  /// Registrar visita a una pantalla
  static Future<void> logScreenView(String screenName) async {
    await _safeLogEvent(() => _analytics.logScreenView(
      screenName: screenName,
      screenClass: screenName,
    ));
      Logger.debug('Screen view: $screenName', 'ANALYTICS');
    } catch (e) {
      Logger.error('Error logging screen view', error: e, tag: 'ANALYTICS');
    }
  }

  // ==================== FIRESTORE OPERATIONS ====================

  /// Registrar lectura de Firestore (para medir costos)
  static Future<void> logFirestoreRead({
    required String collection,
    required int documentsRead,
    String? queryType, // 'list', 'get', 'snapshot'
  }) async {
    try {
      await _analytics.logEvent(
        name: 'firestore_read',
        parameters: {
          'collection': collection,
          'docs_count': documentsRead,
          'query_type': queryType ?? 'unknown',
        },
      ).catchError((e) => null); // Ignorar errores en web
      Logger.debug(
        'Firestore read: $collection ($documentsRead docs)',
        'ANALYTICS',
      );
    } catch (e) {
      Logger.error('Error logging firestore read', error: e, tag: 'ANALYTICS');
    }
  }

  /// Registrar escritura en Firestore
  static Future<void> logFirestoreWrite({
    required String collection,
    required String operation, // 'create', 'update', 'delete'
  }) async {
    try {
      await _analytics.logEvent(
        name: 'firestore_write',
        parameters: {
          'collection': collection,
          'operation': operation,
        },
      ).catchError((e) => null);
    } catch (e) {
      Logger.error('Error logging firestore write', error: e, tag: 'ANALYTICS');
    }
  }

  // ==================== USER ACTIONS ====================

  /// Registrar creación de equipo
  static Future<void> logTeamCreated() async {
    try {
      await _analytics.logEvent(name: 'team_created');
      Logger.debug('Team created event logged', 'ANALYTICS');
    } catch (e) {
      Logger.error('Error logging team created', error: e, tag: 'ANALYTICS');
    }
  }

  /// Registrar unión a equipo
  static Future<void> logTeamJoined() async {
    try {
      await _analytics.logEvent(name: 'team_joined');
    } catch (e) {
      Logger.error('Error logging team joined', error: e, tag: 'ANALYTICS');
    }
  }

  /// Registrar creación de multa
  static Future<void> logFineCreated(double amount) async {
    try {
      await _analytics.logEvent(
        name: 'fine_created',
        parameters: {'amount': amount},
      );
    } catch (e) {
      Logger.error('Error logging fine created', error: e, tag: 'ANALYTICS');
    }
  }

  /// Registrar pago realizado
  static Future<void> logPaymentRegistered(double amount) async {
    try {
      await _analytics.logEvent(
        name: 'payment_registered',
        parameters: {'amount': amount},
      );
    } catch (e) {
      Logger.error('Error logging payment', error: e, tag: 'ANALYTICS');
    }
  }

  /// Registrar gasto creado
  static Future<void> logExpenseCreated(double amount) async {
    try {
      await _analytics.logEvent(
        name: 'expense_created',
        parameters: {'amount': amount},
      );
    } catch (e) {
      Logger.error('Error logging expense', error: e, tag: 'ANALYTICS');
    }
  }

  /// Registrar descarga de backup
  static Future<void> logBackupDownloaded() async {
    try {
      await _analytics.logEvent(name: 'backup_downloaded');
    } catch (e) {
      Logger.error('Error logging backup', error: e, tag: 'ANALYTICS');
    }
  }

  /// Registrar error de la app
  static Future<void> logError(String errorMessage) async {
    try {
      await _analytics.logEvent(
        name: 'app_error',
        parameters: {'message': errorMessage},
      );
    } catch (e) {
      Logger.error('Error logging app error', error: e, tag: 'ANALYTICS');
    }
  }

  // ==================== PERFORMANCE MONITORING ====================

  /// Crear trace de performance personalizado
  /// Ejemplo: medir tiempo de carga de pantalla
  static Future<Trace> startTrace(String traceName) async {
    final trace = _performance.newTrace(traceName);
    await trace.start();
    return trace;
  }

  /// Finalizar trace de performance
  static Future<void> stopTrace(Trace trace) async {
    await trace.stop();
  }

  /// Medir tiempo de operación (wrapper fácil)
  /// Ejemplo:
  /// ```dart
  /// await AnalyticsService.measurePerformance(
  ///   'load_fines_screen',
  ///   () async {
  ///     // Código a medir
  ///   },
  /// );
  /// ```
  static Future<T> measurePerformance<T>(
    String operationName,
    Future<T> Function() operation,
  ) async {
    final trace = await startTrace(operationName);
    try {
      final result = await operation();
      await stopTrace(trace);
      return result;
    } catch (e) {
      await stopTrace(trace);
      rethrow;
    }
  }

  // ==================== USER PROPERTIES ====================

  /// Establecer propiedad de usuario (para segmentación)
  static Future<void> setUserProperty({
    required String name,
    required String value,
  }) async {
    try {
      await _analytics.setUserProperty(name: name, value: value);
    } catch (e) {
      Logger.error('Error setting user property', error: e, tag: 'ANALYTICS');
    }
  }

  /// Identificar usuario
  static Future<void> setUserId(String userId) async {
    try {
      await _analytics.setUserId(id: userId);
    } catch (e) {
      Logger.error('Error setting user ID', error: e, tag: 'ANALYTICS');
    }
  }
}
