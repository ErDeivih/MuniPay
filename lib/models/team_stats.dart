/// **TeamStats - Agregaciones Pre-Calculadas**
///
/// **Problema:** Cargar estadísticas requiere:
/// - Leer TODAS las multas (500+ docs)
/// - Leer TODOS los pagos (300+ docs)
/// - Leer TODOS los gastos (100+ docs)
/// = 900+ lecturas Firestore CADA VEZ que abres estadísticas
///
/// **Solución:** Documento único con totales actualizados en tiempo real
/// - 1 lectura en lugar de 900
/// - Reducción: 99.9%
///
/// **Actualización:** Cada vez que se crea/edita/elimina multa/pago/gasto
class TeamStats {
  final String teamId;

  // Totales generales
  final int totalFines;
  final double totalFinesAmount;
  final int totalPayments;
  final double totalPaymentsAmount;
  final int totalExpenses;
  final double totalExpensesAmount;

  // Estadísticas de jugadores (top 10)
  final Map<String, PlayerStats> playerStats; // playerId -> stats

  // Estadísticas de sanciones (top 10)
  final Map<String, SanctionStats> sanctionStats; // sanctionId -> stats

  // Tendencias (últimos 12 meses)
  final Map<String, MonthlyStats> monthlyStats; // "2026-02" -> stats

  // Metadata
  final DateTime lastUpdated;
  final int version; // Para migraciones

  TeamStats({
    required this.teamId,
    required this.totalFines,
    required this.totalFinesAmount,
    required this.totalPayments,
    required this.totalPaymentsAmount,
    required this.totalExpenses,
    required this.totalExpensesAmount,
    required this.playerStats,
    required this.sanctionStats,
    required this.monthlyStats,
    required this.lastUpdated,
    this.version = 1,
  });

  factory TeamStats.empty(String teamId) {
    return TeamStats(
      teamId: teamId,
      totalFines: 0,
      totalFinesAmount: 0,
      totalPayments: 0,
      totalPaymentsAmount: 0,
      totalExpenses: 0,
      totalExpensesAmount: 0,
      playerStats: {},
      sanctionStats: {},
      monthlyStats: {},
      lastUpdated: DateTime.now(),
      version: 1,
    );
  }

  factory TeamStats.fromJson(Map<String, dynamic> json) {
    return TeamStats(
      teamId: json['teamId'] ?? '',
      totalFines: json['totalFines'] ?? 0,
      totalFinesAmount: (json['totalFinesAmount'] ?? 0).toDouble(),
      totalPayments: json['totalPayments'] ?? 0,
      totalPaymentsAmount: (json['totalPaymentsAmount'] ?? 0).toDouble(),
      totalExpenses: json['totalExpenses'] ?? 0,
      totalExpensesAmount: (json['totalExpensesAmount'] ?? 0).toDouble(),
      playerStats: (json['playerStats'] as Map<String, dynamic>?)
              ?.map((key, value) =>
                  MapEntry(key, PlayerStats.fromJson(value)))
              .cast<String, PlayerStats>() ??
          {},
      sanctionStats: (json['sanctionStats'] as Map<String, dynamic>?)
              ?.map((key, value) =>
                  MapEntry(key, SanctionStats.fromJson(value)))
              .cast<String, SanctionStats>() ??
          {},
      monthlyStats: (json['monthlyStats'] as Map<String, dynamic>?)
              ?.map((key, value) =>
                  MapEntry(key, MonthlyStats.fromJson(value)))
              .cast<String, MonthlyStats>() ??
          {},
      lastUpdated: json['lastUpdated'] != null
          ? DateTime.parse(json['lastUpdated'])
          : DateTime.now(),
      version: json['version'] ?? 1,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'teamId': teamId,
      'totalFines': totalFines,
      'totalFinesAmount': totalFinesAmount,
      'totalPayments': totalPayments,
      'totalPaymentsAmount': totalPaymentsAmount,
      'totalExpenses': totalExpenses,
      'totalExpensesAmount': totalExpensesAmount,
      'playerStats': playerStats.map((key, value) => MapEntry(key, value.toJson())),
      'sanctionStats': sanctionStats.map((key, value) => MapEntry(key, value.toJson())),
      'monthlyStats': monthlyStats.map((key, value) => MapEntry(key, value.toJson())),
      'lastUpdated': lastUpdated.toIso8601String(),
      'version': version,
    };
  }

  /// Saldo pendiente (multas - pagos)
  double get pendingBalance => totalFinesAmount - totalPaymentsAmount;

  /// Balance total (saldo - gastos)
  double get totalBalance => pendingBalance - totalExpensesAmount;
}

/// Estadísticas de un jugador
class PlayerStats {
  final String playerId;
  final String playerName;
  final int finesCount;
  final double finesAmount;
  final int paymentsCount;
  final double paymentsAmount;

  PlayerStats({
    required this.playerId,
    required this.playerName,
    required this.finesCount,
    required this.finesAmount,
    required this.paymentsCount,
    required this.paymentsAmount,
  });

  factory PlayerStats.fromJson(Map<String, dynamic> json) {
    return PlayerStats(
      playerId: json['playerId'] ?? '',
      playerName: json['playerName'] ?? '',
      finesCount: json['finesCount'] ?? 0,
      finesAmount: (json['finesAmount'] ?? 0).toDouble(),
      paymentsCount: json['paymentsCount'] ?? 0,
      paymentsAmount: (json['paymentsAmount'] ?? 0).toDouble(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'playerId': playerId,
      'playerName': playerName,
      'finesCount': finesCount,
      'finesAmount': finesAmount,
      'paymentsCount': paymentsCount,
      'paymentsAmount': paymentsAmount,
    };
  }

  double get pendingAmount => finesAmount - paymentsAmount;
}

/// Estadísticas de una sanción
class SanctionStats {
  final String sanctionId;
  final String sanctionName;
  final int count;
  final double totalAmount;

  SanctionStats({
    required this.sanctionId,
    required this.sanctionName,
    required this.count,
    required this.totalAmount,
  });

  factory SanctionStats.fromJson(Map<String, dynamic> json) {
    return SanctionStats(
      sanctionId: json['sanctionId'] ?? '',
      sanctionName: json['sanctionName'] ?? '',
      count: json['count'] ?? 0,
      totalAmount: (json['totalAmount'] ?? 0).toDouble(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'sanctionId': sanctionId,
      'sanctionName': sanctionName,
      'count': count,
      'totalAmount': totalAmount,
    };
  }
}

/// Estadísticas mensuales
class MonthlyStats {
  final String month; // "2026-02"
  final int finesCount;
  final double finesAmount;
  final int paymentsCount;
  final double paymentsAmount;
  final int expensesCount;
  final double expensesAmount;

  MonthlyStats({
    required this.month,
    required this.finesCount,
    required this.finesAmount,
    required this.paymentsCount,
    required this.paymentsAmount,
    required this.expensesCount,
    required this.expensesAmount,
  });

  factory MonthlyStats.fromJson(Map<String, dynamic> json) {
    return MonthlyStats(
      month: json['month'] ?? '',
      finesCount: json['finesCount'] ?? 0,
      finesAmount: (json['finesAmount'] ?? 0).toDouble(),
      paymentsCount: json['paymentsCount'] ?? 0,
      paymentsAmount: (json['paymentsAmount'] ?? 0).toDouble(),
      expensesCount: json['expensesCount'] ?? 0,
      expensesAmount: (json['expensesAmount'] ?? 0).toDouble(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'month': month,
      'finesCount': finesCount,
      'finesAmount': finesAmount,
      'paymentsCount': paymentsCount,
      'paymentsAmount': paymentsAmount,
      'expensesCount': expensesCount,
      'expensesAmount': expensesAmount,
    };
  }
}
