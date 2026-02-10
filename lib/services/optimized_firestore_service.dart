import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:uuid/uuid.dart';
import '../models/models.dart';
import '../models/team_stats.dart';
import '../utils/logger.dart';
import 'firestore_service.dart';
import 'cache_service.dart';
import 'stats_aggregation_service.dart';
import 'analytics_service.dart';

/// **OptimizedFirestoreService - Wrapper con Caché y Agregaciones**
///
/// **Objetivo:** Reducir lecturas Firestore 90%
///
/// **Estrategia:**
/// 1. Intentar leer del caché primero
/// 2. Si caché expiró → Leer de Firestore + Cachear
/// 3. Usar stats agregadas en lugar de queries pesadas
/// 4. Trackear todas las lecturas con Analytics
///
/// **Uso:**
/// ```dart
/// // En lugar de FirestoreService.getTeamFines()
/// final fines = await OptimizedFirestoreService().getFines(teamId);
/// ```
class OptimizedFirestoreService {
  final FirestoreService _firestoreService = FirestoreService();
  final CacheService _cacheService = CacheService();
  final StatsAggregationService _statsService = StatsAggregationService();
  final AnalyticsService _analyticsService = AnalyticsService();

  static final OptimizedFirestoreService _instance = OptimizedFirestoreService._internal();
  factory OptimizedFirestoreService() => _instance;
  OptimizedFirestoreService._internal();

  // ==================== TEAMS ====================

  /// Obtener team (con caché)
  Future<Team?> getTeam(String teamId) async {
    try {
      // 1. Intentar leer del caché
      final cached = _cacheService.getCachedTeam(teamId);
      if (cached != null) {
        Logger.firebase('Team $teamId obtenido del caché (0 lecturas)', 'CACHE_HIT');
        return cached;
      }

      // 2. Leer de Firestore
      Logger.firebase('Caché miss, leyendo team de Firestore', 'CACHE_MISS');
      final team = await _firestoreService.getTeamById(teamId);
      
      // 3. Trackear lectura
      await _analyticsService.logFirestoreRead('teams', 1, 'single_read');
      
      // 4. Cachear
      if (team != null) {
        await _cacheService.cacheTeam(team);
      }

      return team;
    } catch (e) {
      Logger.firebase('Error al obtener team: $e', 'ERROR');
      return null;
    }
  }

  // ==================== TEAM MEMBERS ====================

  /// Obtener members de un team (con caché)
  Future<List<TeamMember>> getTeamMembers(String teamId) async {
    try {
      // 1. Caché
      final cached = _cacheService.getCachedTeamMembers(teamId);
      if (cached != null) {
        Logger.firebase('${cached.length} members obtenidos del caché', 'CACHE_HIT');
        return cached;
      }

      // 2. Firestore
      Logger.firebase('Caché miss, leyendo members de Firestore', 'CACHE_MISS');
      final members = await _firestoreService.getTeamMembers(teamId);
      
      // 3. Trackear
      await _analyticsService.logFirestoreRead('teamMembers', members.length, 'list_read');
      
      // 4. Cachear
      await _cacheService.cacheTeamMembers(teamId, members);

      return members;
    } catch (e) {
      Logger.firebase('Error al obtener members: $e', 'ERROR');
      return [];
    }
  }

  // ==================== FINES ====================

  /// Obtener multas (con caché y paginación futura)
  Future<List<Fine>> getFines(String teamId, {int limit = 20, DocumentSnapshot? startAfter}) async {
    try {
      // Si no hay paginación (limit default), intentar caché
      if (limit == 20 && startAfter == null) {
        final cached = _cacheService.getCachedFines(teamId);
        if (cached != null) {
          Logger.firebase('${cached.length} multas del caché', 'CACHE_HIT');
          // Retornar solo las primeras 20 (paginación en cliente)
          return cached.take(limit).toList();
        }
      }

      // Leer de Firestore
      Logger.firebase('Leyendo multas de Firestore (limit: $limit)', 'CACHE_MISS');
      
      // Usar método directo de FirestoreService
      // TODO: Modificar FirestoreService para aceptar paginación
      final fines = await _firestoreService.getAllFinesForExport(teamId);
      
      // Trackear
      await _analyticsService.logFirestoreRead('fines', fines.length, 'list_read');
      
      // Cachear TODAS (para futuras lecturas)
      await _cacheService.cacheFines(teamId, fines);

      // Retornar solo las solicitadas
      return fines.take(limit).toList();
    } catch (e) {
      Logger.firebase('Error al obtener multas: $e', 'ERROR');
      return [];
    }
  }

  /// Crear multa (invalida caché + actualiza stats)
  Future<String?> createFine({
    required String teamId,
    required String jugadorId,
    required String jugadorName,
    required String sancionId,
    required String sancionNombre,
    required double monto,
    required DateTime fecha,
    required String estado,
    required String creadoPor,
  }) async {
    try {
      // 1. Crear multa en Firestore
      final fine = Fine(
        id: const Uuid().v4(),
        teamId: teamId,
        jugadorId: jugadorId,
        jugadorName: jugadorName,
        sancionId: sancionId,
        sancionNombre: sancionNombre,
        monto: monto,
        montoPagado: 0,
        estado: estado,
        fecha: fecha,
        creadoPor: creadoPor,
        fechaCreacion: DateTime.now(),
      );

      await _firestoreService.createFine(fine);

      // 2. Invalidar caché (para forzar recarga)
      await _cacheService.invalidateFines(teamId);
      Logger.firebase('Caché de multas invalidado', 'CACHE');

      // 3. Actualizar stats agregadas
      await _statsService.updateStatsOnFineCreated(fine);

      // 4. Trackear
      await _analyticsService.logFineCreated(monto);
      await _analyticsService.logFirestoreWrite('fines', 'create');

      return fine.id;
    } catch (e) {
      Logger.firebase('Error al crear multa: $e', 'ERROR');
      return null;
    }
  }

  // ==================== PAYMENTS ====================

  /// Obtener pagos (con caché)
  Future<List<Payment>> getPayments(String teamId, {int limit = 20}) async {
    try {
      if (limit == 20) {
        final cached = _cacheService.getCachedPayments(teamId);
        if (cached != null) {
          Logger.firebase('${cached.length} pagos del caché', 'CACHE_HIT');
          return cached.take(limit).toList();
        }
      }

      Logger.firebase('Leyendo pagos de Firestore', 'CACHE_MISS');
      final payments = await _firestoreService.getAllPaymentsForExport(teamId);
      
      await _analyticsService.logFirestoreRead('payments', payments.length, 'list_read');
      await _cacheService.cachePayments(teamId, payments);

      return payments.take(limit).toList();
    } catch (e) {
      Logger.firebase('Error al obtener pagos: $e', 'ERROR');
      return [];
    }
  }

  /// Registrar pago (invalida caché + actualiza stats)
  Future<bool> registerPayment({
    required String teamId,
    required String fineId,
    required String playerId,
    required String playerName,
    required double amount,
    required String registradoPor,
  }) async {
    try {
      // 1. Registrar pago en Firestore
      final payment = Payment(
        id: const Uuid().v4(),
        teamId: teamId,
        fineId: fineId,
        jugadorId: playerId,
        jugadorName: playerName,
        montoPagado: amount,
        fechaPago: DateTime.now(),
        registradoPor: registradoPor,
      );

      await _firestoreService.registerPayment(
        fineId: fineId,
        jugadorId: playerId,
        montoPagado: amount,
        teamId: teamId,
        registradoPor: registradoPor,
      );

      // 2. Invalidar caché
      await _cacheService.invalidatePayments(teamId);
      await _cacheService.invalidateFines(teamId); // La multa cambió su estado

      // 3. Actualizar stats
      await _statsService.updateStatsOnPaymentCreated(payment, teamId, playerId, playerName);

      // 4. Trackear
      await _analyticsService.logPaymentRegistered(amount);
      await _analyticsService.logFirestoreWrite('payments', 'create');

      return true;
    } catch (e) {
      Logger.firebase('Error al registrar pago: $e', 'ERROR');
      return false;
    }
  }

  // ==================== EXPENSES ====================

  /// Obtener gastos (con caché)
  Future<List<Expense>> getExpenses(String teamId, {int limit = 20}) async {
    try {
      if (limit == 20) {
        final cached = _cacheService.getCachedExpenses(teamId);
        if (cached != null) {
          Logger.firebase('${cached.length} gastos del caché', 'CACHE_HIT');
          return cached.take(limit).toList();
        }
      }

      Logger.firebase('Leyendo gastos de Firestore', 'CACHE_MISS');
      final expenses = await _firestoreService.getAllExpensesForExport(teamId);
      
      await _analyticsService.logFirestoreRead('expenses', expenses.length, 'list_read');
      await _cacheService.cacheExpenses(teamId, expenses);

      return expenses.take(limit).toList();
    } catch (e) {
      Logger.firebase('Error al obtener gastos: $e', 'ERROR');
      return [];
    }
  }

  /// Crear gasto (invalida caché + actualiza stats)
  Future<String?> createExpense({
    required String teamId,
    required String concepto,
    required double monto,
    required DateTime fecha,
    String? descripcion,
    required String creadoPor,
  }) async {
    try {
      final expense = Expense(
        id: const Uuid().v4(),
        teamId: teamId,
        concepto: concepto,
        monto: monto,
        fecha: fecha,
        descripcion: descripcion,
        creadoPor: creadoPor,
        fechaCreacion: DateTime.now(),
      );

      await _firestoreService.createExpense(expense);

      await _cacheService.invalidateExpenses(teamId);
      await _statsService.updateStatsOnExpenseCreated(expense);
      
      await _analyticsService.logExpenseCreated(monto);
      await _analyticsService.logFirestoreWrite('expenses', 'create');

      return expense.id;
    } catch (e) {
      Logger.firebase('Error al crear gasto: $e', 'ERROR');
      return null;
    }
  }

  // ==================== STATISTICS (CON AGREGACIONES) ====================

  /// Obtener estadísticas del team (1 lectura en lugar de 900+)
  Future<TeamStats?> getTeamStats(String teamId) async {
    try {
      Logger.firebase('Obteniendo stats agregadas (1 lectura)', 'STATS');
      
      final stats = await _statsService.getTeamStats(teamId);
      
      // Trackear (solo 1 lectura)
      await _analyticsService.logFirestoreRead('teamStats', 1, 'aggregated_stats');

      return stats;
    } catch (e) {
      Logger.firebase('Error al obtener stats: $e', 'ERROR');
      return null;
    }
  }

  /// Recalcular stats (solo si hay inconsistencias)
  Future<void> rebuildStats(String teamId) async {
    try {
      Logger.firebase('Recalculando stats de $teamId...', 'STATS');
      await _statsService.rebuildTeamStats(teamId);
    } catch (e) {
      Logger.firebase('Error al recalcular stats: $e', 'ERROR');
    }
  }

  // ==================== CACHE MANAGEMENT ====================

  /// Limpiar caché al cerrar sesión
  Future<void> clearCacheOnLogout() async {
    await _cacheService.clearAll();
    Logger.firebase('Caché limpiado tras logout', 'CACHE');
  }

  /// Invalidar caché manualmente (botón "Refrescar")
  Future<void> refreshCache(String teamId) async {
    await _cacheService.clearTeamCache(teamId);
    Logger.firebase('Caché de $teamId limpiado manualmente', 'CACHE');
  }

  /// Estadísticas del caché (para debugging)
  Map<String, dynamic> getCacheStats() {
    return _cacheService.getStats();
  }
}
