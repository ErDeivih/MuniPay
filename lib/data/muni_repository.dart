import 'dart:typed_data';

import '../models/models.dart';

/// Interfaz de acceso a los datos y ficheros de MuniPay.
///
/// La implementación por defecto es [ApiMuniRepository] (servidor propio con
/// SQLite/PostgreSQL y disco local). Las pantallas solo dependen de esta
/// interfaz, de modo que se puede sustituir por otra sin tocar la UI.
abstract class MuniRepository {
  // ==================== EQUIPOS ====================
  Stream<List<Team>> getUserTeams(String userId);
  Future<String> createTeam({
    required String nombre,
    required String userId,
    required String userName,
    required String userEmail,
  });
  Future<void> joinTeam({
    required String code,
    required String userId,
    required String userName,
    required String userEmail,
  });
  Future<Team?> getTeamById(String teamId);
  Stream<Team?> getTeamStream(String teamId);
  Stream<List<TeamMember>> getTeamMembers(String teamId);
  Future<List<TeamMember>> getTeamMembersOnce(String teamId);
  Future<String> getUserRole(String teamId, String userId);
  Future<String> generateNewInvitationCode(String teamId);
  Future<void> toggleAcceptingMembers(String teamId, bool accepting);
  Future<void> updateMemberRole({
    required String teamId,
    required String userId,
    required String newRole,
  });
  Future<void> leaveTeam({
    required String teamId,
    required String userId,
    required String userName,
  });
  Future<void> kickPlayer({
    required String teamId,
    required String userId,
    required String userName,
  });

  // ==================== SANCIONES ====================
  Stream<List<Sanction>> getTeamSanctions(String teamId);
  Future<String> createSanction({
    required String teamId,
    required String nombre,
    required double monto,
    String? descripcionIncremento,
    bool tieneMultiplicador = false,
    String? unidadMultiplicador,
    double? valorMultiplicador,
  });
  Future<void> updateSanction({
    required String sanctionId,
    required String nombre,
    required double monto,
    String? descripcionIncremento,
  });
  Future<void> deleteSanction(String sanctionId);

  // ==================== JUGADORES TEMPORALES ====================
  Stream<List<TempPlayer>> getTempPlayers(String teamId);
  Future<String> createTempPlayer({
    required String teamId,
    required String nombre,
    required String apellido,
  });
  Future<void> deleteTempPlayer(String tempPlayerId);
  Future<void> linkTempPlayerToUser({
    required String tempPlayerId,
    required String userId,
    required String userName,
  });

  // ==================== MULTAS ====================
  Stream<List<Fine>> getTeamFines(String teamId, {String? estado});
  Future<String> createFine({
    required String teamId,
    String? jugadorId,
    String? tempPlayerId,
    String? sancionId,
    required double monto,
    String? notas,
    required String creadoPor,
    required String jugadorName,
    required String sancionName,
    double? cantidadMultiplicador,
    String? detalleCalculo,
  });
  Future<void> deleteFine(String fineId, String teamId);
  Future<Fine?> getFineById(String fineId);
  Stream<List<Fine>> getPlayerFines(String teamId, String jugadorId);
  Future<Map<String, double>> getPlayerStats(String teamId, String jugadorId);
  Future<Map<String, double>> getTeamStats(String teamId);

  // ==================== PAGOS ====================
  Stream<List<Payment>> getTeamPayments(String teamId);
  Stream<List<Payment>> getFinePayments(String fineId, String teamId);
  Future<void> registerPayment({
    required String fineId,
    required String teamId,
    required String jugadorId,
    required double montoPagado,
    required String registradoPor,
    required String jugadorName,
  });
  Future<void> deletePayment(String paymentId);

  // ==================== GASTOS ====================
  Stream<List<TeamExpense>> getTeamExpenses(String teamId);
  Future<List<TeamExpense>> getTeamExpensesOnce(String teamId);
  Future<String> createExpense({
    required String teamId,
    required double monto,
    required String concepto,
    String? descripcion,
    required String registradoPor,
    required String registradoPorNombre,
  });
  Future<void> updateExpense({
    required String expenseId,
    required double monto,
    required String concepto,
    String? descripcion,
  });
  Future<void> deleteExpense(String expenseId);
  Future<Map<String, double>> getTeamFinancialStats(String teamId);

  // ==================== EXPORTACIÓN / FICHEROS ====================
  Future<List<Fine>> getAllFinesForExport(String teamId);
  Future<List<Payment>> getAllPaymentsForExport(String teamId);
  Future<Map<String, String>> uploadTeamPhoto(String teamId, Uint8List bytes, {String contentType});
  Future<void> deleteTeamPhoto(String teamId);
}
