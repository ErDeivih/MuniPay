import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/team_stats.dart';
import '../models/fine.dart';
import '../models/payment.dart';
import '../models/expense.dart';
import '../utils/logger.dart';

/// **StatsAggregationService - Mantenimiento de Estadísticas Pre-Calculadas**
///
/// **Flujo:**
/// 1. Usuario crea multa → updateStatsOnFineCreated()
/// 2. Usuario registra pago → updateStatsOnPaymentCreated()
/// 3. Usuario crea gasto → updateStatsOnExpenseCreated()
/// 4. Actualización incremental (solo suma/resta valores modificados)
///
/// **Resultado:** Pantalla de estadísticas lee 1 doc en lugar de 900+
class StatsAggregationService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // ==================== INICIALIZACIÓN ====================

  /// Crear documento de stats para un team nuevo
  Future<void> initializeTeamStats(String teamId) async {
    try {
      final stats = TeamStats.empty(teamId);
      await _firestore
          .collection('teamStats')
          .doc(teamId)
          .set(stats.toJson());

      Logger.firebase('Stats inicializados para team $teamId', 'STATS');
    } catch (e) {
      Logger.firebase('Error al inicializar stats: $e', 'ERROR');
    }
  }

  /// Obtener stats de un team (1 lectura Firestore)
  Future<TeamStats?> getTeamStats(String teamId) async {
    try {
      final doc = await _firestore
          .collection('teamStats')
          .doc(teamId)
          .get();

      if (!doc.exists) {
        // Crear stats si no existen
        await initializeTeamStats(teamId);
        return TeamStats.empty(teamId);
      }

      return TeamStats.fromJson(doc.data()!);
    } catch (e) {
      Logger.firebase('Error al leer stats: $e', 'ERROR');
      return null;
    }
  }

  // ==================== ACTUALIZACIÓN INCREMENTAL ====================

  /// Actualizar stats cuando se crea una multa
  Future<void> updateStatsOnFineCreated(Fine fine) async {
    try {
      final statsRef = _firestore.collection('teamStats').doc(fine.teamId);

      await _firestore.runTransaction((transaction) async {
        final snapshot = await transaction.get(statsRef);

        if (!snapshot.exists) {
          // Crear stats si no existen
          final stats = TeamStats.empty(fine.teamId);
          transaction.set(statsRef, stats.toJson());
        }

        final stats = TeamStats.fromJson(snapshot.data()!);

        // Actualizar totales
        final newTotalFines = stats.totalFines + 1;
        final newTotalAmount = stats.totalFinesAmount + fine.monto;

        // Actualizar stats del jugador
        final playerStats = Map<String, PlayerStats>.from(stats.playerStats);
        final playerId = fine.jugadorId;

        if (playerStats.containsKey(playerId)) {
          final current = playerStats[playerId]!;
          playerStats[playerId] = PlayerStats(
            playerId: playerId,
            playerName: fine.jugadorName,
            finesCount: current.finesCount + 1,
            finesAmount: current.finesAmount + fine.monto,
            paymentsCount: current.paymentsCount,
            paymentsAmount: current.paymentsAmount,
          );
        } else {
          playerStats[playerId] = PlayerStats(
            playerId: playerId,
            playerName: fine.jugadorName,
            finesCount: 1,
            finesAmount: fine.monto,
            paymentsCount: 0,
            paymentsAmount: 0,
          );
        }

        // Actualizar stats de sanción
        final sanctionStats = Map<String, SanctionStats>.from(stats.sanctionStats);
        final sanctionId = fine.sancionId;

        if (sanctionStats.containsKey(sanctionId)) {
          final current = sanctionStats[sanctionId]!;
          sanctionStats[sanctionId] = SanctionStats(
            sanctionId: sanctionId,
            sanctionName: fine.sancionNombre,
            count: current.count + 1,
            totalAmount: current.totalAmount + fine.monto,
          );
        } else {
          sanctionStats[sanctionId] = SanctionStats(
            sanctionId: sanctionId,
            sanctionName: fine.sancionNombre,
            count: 1,
            totalAmount: fine.monto,
          );
        }

        // Actualizar stats mensuales
        final monthlyStats = Map<String, MonthlyStats>.from(stats.monthlyStats);
        final monthKey = '${fine.fecha.year}-${fine.fecha.month.toString().padLeft(2, '0')}';

        if (monthlyStats.containsKey(monthKey)) {
          final current = monthlyStats[monthKey]!;
          monthlyStats[monthKey] = MonthlyStats(
            month: monthKey,
            finesCount: current.finesCount + 1,
            finesAmount: current.finesAmount + fine.monto,
            paymentsCount: current.paymentsCount,
            paymentsAmount: current.paymentsAmount,
            expensesCount: current.expensesCount,
            expensesAmount: current.expensesAmount,
          );
        } else {
          monthlyStats[monthKey] = MonthlyStats(
            month: monthKey,
            finesCount: 1,
            finesAmount: fine.monto,
            paymentsCount: 0,
            paymentsAmount: 0,
            expensesCount: 0,
            expensesAmount: 0,
          );
        }

        // Guardar actualización
        transaction.update(statsRef, {
          'totalFines': newTotalFines,
          'totalFinesAmount': newTotalAmount,
          'playerStats': playerStats.map((k, v) => MapEntry(k, v.toJson())),
          'sanctionStats': sanctionStats.map((k, v) => MapEntry(k, v.toJson())),
          'monthlyStats': monthlyStats.map((k, v) => MapEntry(k, v.toJson())),
          'lastUpdated': DateTime.now().toIso8601String(),
        });
      });

      Logger.firebase('Stats actualizados tras crear multa', 'STATS');
    } catch (e) {
      Logger.firebase('Error al actualizar stats: $e', 'ERROR');
    }
  }

  /// Actualizar stats cuando se registra un pago
  Future<void> updateStatsOnPaymentCreated(Payment payment, String teamId, String playerId, String playerName) async {
    try {
      final statsRef = _firestore.collection('teamStats').doc(teamId);

      await _firestore.runTransaction((transaction) async {
        final snapshot = await transaction.get(statsRef);

        if (!snapshot.exists) {
          final stats = TeamStats.empty(teamId);
          transaction.set(statsRef, stats.toJson());
        }

        final stats = TeamStats.fromJson(snapshot.data()!);

        // Actualizar totales
        final newTotalPayments = stats.totalPayments + 1;
        final newTotalAmount = stats.totalPaymentsAmount + payment.montoPagado;

        // Actualizar stats del jugador
        final playerStats = Map<String, PlayerStats>.from(stats.playerStats);

        if (playerStats.containsKey(playerId)) {
          final current = playerStats[playerId]!;
          playerStats[playerId] = PlayerStats(
            playerId: playerId,
            playerName: playerName,
            finesCount: current.finesCount,
            finesAmount: current.finesAmount,
            paymentsCount: current.paymentsCount + 1,
            paymentsAmount: current.paymentsAmount + payment.montoPagado,
          );
        } else {
          playerStats[playerId] = PlayerStats(
            playerId: playerId,
            playerName: playerName,
            finesCount: 0,
            finesAmount: 0,
            paymentsCount: 1,
            paymentsAmount: payment.montoPagado,
          );
        }

        // Actualizar stats mensuales
        final monthlyStats = Map<String, MonthlyStats>.from(stats.monthlyStats);
        final monthKey = '${payment.fechaPago.year}-${payment.fechaPago.month.toString().padLeft(2, '0')}';

        if (monthlyStats.containsKey(monthKey)) {
          final current = monthlyStats[monthKey]!;
          monthlyStats[monthKey] = MonthlyStats(
            month: monthKey,
            finesCount: current.finesCount,
            finesAmount: current.finesAmount,
            paymentsCount: current.paymentsCount + 1,
            paymentsAmount: current.paymentsAmount + payment.montoPagado,
            expensesCount: current.expensesCount,
            expensesAmount: current.expensesAmount,
          );
        } else {
          monthlyStats[monthKey] = MonthlyStats(
            month: monthKey,
            finesCount: 0,
            finesAmount: 0,
            paymentsCount: 1,
            paymentsAmount: payment.montoPagado,
            expensesCount: 0,
            expensesAmount: 0,
          );
        }

        transaction.update(statsRef, {
          'totalPayments': newTotalPayments,
          'totalPaymentsAmount': newTotalAmount,
          'playerStats': playerStats.map((k, v) => MapEntry(k, v.toJson())),
          'monthlyStats': monthlyStats.map((k, v) => MapEntry(k, v.toJson())),
          'lastUpdated': DateTime.now().toIso8601String(),
        });
      });

      Logger.firebase('Stats actualizados tras crear pago', 'STATS');
    } catch (e) {
      Logger.firebase('Error al actualizar stats: $e', 'ERROR');
    }
  }

  /// Actualizar stats cuando se crea un gasto
  Future<void> updateStatsOnExpenseCreated(Expense expense) async {
    try {
      final statsRef = _firestore.collection('teamStats').doc(expense.teamId);

      await _firestore.runTransaction((transaction) async {
        final snapshot = await transaction.get(statsRef);

        if (!snapshot.exists) {
          final stats = TeamStats.empty(expense.teamId);
          transaction.set(statsRef, stats.toJson());
        }

        final stats = TeamStats.fromJson(snapshot.data()!);

        // Actualizar totales
        final newTotalExpenses = stats.totalExpenses + 1;
        final newTotalAmount = stats.totalExpensesAmount + expense.monto;

        // Actualizar stats mensuales
        final monthlyStats = Map<String, MonthlyStats>.from(stats.monthlyStats);
        final monthKey = '${expense.fecha.year}-${expense.fecha.month.toString().padLeft(2, '0')}';

        if (monthlyStats.containsKey(monthKey)) {
          final current = monthlyStats[monthKey]!;
          monthlyStats[monthKey] = MonthlyStats(
            month: monthKey,
            finesCount: current.finesCount,
            finesAmount: current.finesAmount,
            paymentsCount: current.paymentsCount,
            paymentsAmount: current.paymentsAmount,
            expensesCount: current.expensesCount + 1,
            expensesAmount: current.expensesAmount + expense.monto,
          );
        } else {
          monthlyStats[monthKey] = MonthlyStats(
            month: monthKey,
            finesCount: 0,
            finesAmount: 0,
            paymentsCount: 0,
            paymentsAmount: 0,
            expensesCount: 1,
            expensesAmount: expense.monto,
          );
        }

        transaction.update(statsRef, {
          'totalExpenses': newTotalExpenses,
          'totalExpensesAmount': newTotalAmount,
          'monthlyStats': monthlyStats.map((k, v) => MapEntry(k, v.toJson())),
          'lastUpdated': DateTime.now().toIso8601String(),
        });
      });

      Logger.firebase('Stats actualizados tras crear gasto', 'STATS');
    } catch (e) {
      Logger.firebase('Error al actualizar stats: $e', 'ERROR');
    }
  }

  // ==================== RECALCULAR (MANUAL) ====================

  /// Recalcular TODAS las stats desde cero (solo si hay inconsistencias)
  Future<void> rebuildTeamStats(String teamId) async {
    try {
      Logger.firebase('Recalculando stats de $teamId...', 'STATS');

      // Leer todas las multas
      final finesSnapshot = await _firestore
          .collection('fines')
          .where('teamId', isEqualTo: teamId)
          .get();

      // Leer todos los pagos
      final paymentsSnapshot = await _firestore
          .collection('payments')
          .where('teamId', isEqualTo: teamId)
          .get();

      // Leer todos los gastos
      final expensesSnapshot = await _firestore
          .collection('expenses')
          .where('teamId', isEqualTo: teamId)
          .get();

      // Calcular stats
      int totalFines = finesSnapshot.docs.length;
      double totalFinesAmount = 0;
      final playerStats = <String, PlayerStats>{};
      final sanctionStats = <String, SanctionStats>{};
      final monthlyStats = <String, MonthlyStats>{};

      // Procesar multas
      for (final doc in finesSnapshot.docs) {
        final fine = Fine.fromJson(doc.data());
        totalFinesAmount += fine.monto;

        // Player stats
        final playerId = fine.jugadorId;
        if (playerStats.containsKey(playerId)) {
          final current = playerStats[playerId]!;
          playerStats[playerId] = PlayerStats(
            playerId: playerId,
            playerName: fine.jugadorName,
            finesCount: current.finesCount + 1,
            finesAmount: current.finesAmount + fine.monto,
            paymentsCount: current.paymentsCount,
            paymentsAmount: current.paymentsAmount,
          );
        } else {
          playerStats[playerId] = PlayerStats(
            playerId: playerId,
            playerName: fine.jugadorName,
            finesCount: 1,
            finesAmount: fine.monto,
            paymentsCount: 0,
            paymentsAmount: 0,
          );
        }

        // Sanction stats
        final sanctionId = fine.sancionId;
        if (sanctionStats.containsKey(sanctionId)) {
          final current = sanctionStats[sanctionId]!;
          sanctionStats[sanctionId] = SanctionStats(
            sanctionId: sanctionId,
            sanctionName: fine.sancionNombre,
            count: current.count + 1,
            totalAmount: current.totalAmount + fine.monto,
          );
        } else {
          sanctionStats[sanctionId] = SanctionStats(
            sanctionId: sanctionId,
            sanctionName: fine.sancionNombre,
            count: 1,
            totalAmount: fine.monto,
          );
        }

        // Monthly stats
        final monthKey = '${fine.fecha.year}-${fine.fecha.month.toString().padLeft(2, '0')}';
        if (monthlyStats.containsKey(monthKey)) {
          final current = monthlyStats[monthKey]!;
          monthlyStats[monthKey] = MonthlyStats(
            month: monthKey,
            finesCount: current.finesCount + 1,
            finesAmount: current.finesAmount + fine.monto,
            paymentsCount: current.paymentsCount,
            paymentsAmount: current.paymentsAmount,
            expensesCount: current.expensesCount,
            expensesAmount: current.expensesAmount,
          );
        } else {
          monthlyStats[monthKey] = MonthlyStats(
            month: monthKey,
            finesCount: 1,
            finesAmount: fine.monto,
            paymentsCount: 0,
            paymentsAmount: 0,
            expensesCount: 0,
            expensesAmount: 0,
          );
        }
      }

      // Procesar pagos
      int totalPayments = paymentsSnapshot.docs.length;
      double totalPaymentsAmount = 0;

      for (final doc in paymentsSnapshot.docs) {
        final payment = Payment.fromJson(doc.data());
        totalPaymentsAmount += payment.montoPagado;

        // Player stats
        final playerId = payment.jugadorId;
        if (playerStats.containsKey(playerId)) {
          final current = playerStats[playerId]!;
          playerStats[playerId] = PlayerStats(
            playerId: playerId,
            playerName: payment.jugadorName,
            finesCount: current.finesCount,
            finesAmount: current.finesAmount,
            paymentsCount: current.paymentsCount + 1,
            paymentsAmount: current.paymentsAmount + payment.montoPagado,
          );
        } else {
          playerStats[playerId] = PlayerStats(
            playerId: playerId,
            playerName: payment.jugadorName,
            finesCount: 0,
            finesAmount: 0,
            paymentsCount: 1,
            paymentsAmount: payment.montoPagado,
          );
        }

        // Monthly stats
        final monthKey = '${payment.fechaPago.year}-${payment.fechaPago.month.toString().padLeft(2, '0')}';
        if (monthlyStats.containsKey(monthKey)) {
          final current = monthlyStats[monthKey]!;
          monthlyStats[monthKey] = MonthlyStats(
            month: monthKey,
            finesCount: current.finesCount,
            finesAmount: current.finesAmount,
            paymentsCount: current.paymentsCount + 1,
            paymentsAmount: current.paymentsAmount + payment.montoPagado,
            expensesCount: current.expensesCount,
            expensesAmount: current.expensesAmount,
          );
        } else {
          monthlyStats[monthKey] = MonthlyStats(
            month: monthKey,
            finesCount: 0,
            finesAmount: 0,
            paymentsCount: 1,
            paymentsAmount: payment.montoPagado,
            expensesCount: 0,
            expensesAmount: 0,
          );
        }
      }

      // Procesar gastos
      int totalExpenses = expensesSnapshot.docs.length;
      double totalExpensesAmount = 0;

      for (final doc in expensesSnapshot.docs) {
        final expense = Expense.fromJson(doc.data());
        totalExpensesAmount += expense.monto;

        // Monthly stats
        final monthKey = '${expense.fecha.year}-${expense.fecha.month.toString().padLeft(2, '0')}';
        if (monthlyStats.containsKey(monthKey)) {
          final current = monthlyStats[monthKey]!;
          monthlyStats[monthKey] = MonthlyStats(
            month: monthKey,
            finesCount: current.finesCount,
            finesAmount: current.finesAmount,
            paymentsCount: current.paymentsCount,
            paymentsAmount: current.paymentsAmount,
            expensesCount: current.expensesCount + 1,
            expensesAmount: current.expensesAmount + expense.monto,
          );
        } else {
          monthlyStats[monthKey] = MonthlyStats(
            month: monthKey,
            finesCount: 0,
            finesAmount: 0,
            paymentsCount: 0,
            paymentsAmount: 0,
            expensesCount: 1,
            expensesAmount: expense.monto,
          );
        }
      }

      // Guardar stats
      final stats = TeamStats(
        teamId: teamId,
        totalFines: totalFines,
        totalFinesAmount: totalFinesAmount,
        totalPayments: totalPayments,
        totalPaymentsAmount: totalPaymentsAmount,
        totalExpenses: totalExpenses,
        totalExpensesAmount: totalExpensesAmount,
        playerStats: playerStats,
        sanctionStats: sanctionStats,
        monthlyStats: monthlyStats,
        lastUpdated: DateTime.now(),
      );

      await _firestore
          .collection('teamStats')
          .doc(teamId)
          .set(stats.toJson());

      Logger.firebase('Stats recalculados exitosamente', 'STATS');
    } catch (e) {
      Logger.firebase('Error al recalcular stats: $e', 'ERROR');
      rethrow;
    }
  }
}
