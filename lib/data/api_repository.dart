import 'dart:async';
import 'dart:typed_data';

import '../models/models.dart';
import '../services/api_client.dart';
import 'muni_repository.dart';

class ApiMuniRepository implements MuniRepository {
  final ApiClient _api = ApiClient.instance;

  Stream<T> _poll<T>(Future<T> Function() fetch, {Duration interval = const Duration(seconds: 4)}) {
    late StreamController<T> controller;
    Timer? timer;
    bool running = false;
    bool cancelled = false;

    Future<void> tick() async {
      if (running || cancelled) return;
      running = true;
      try {
        final value = await fetch();
        if (!cancelled && !controller.isClosed) controller.add(value);
      } catch (error, stackTrace) {
        if (!cancelled && !controller.isClosed) controller.addError(error, stackTrace);
      } finally {
        running = false;
      }
    }

    controller = StreamController<T>(
      onListen: () {
        tick();
        timer = Timer.periodic(interval, (_) => tick());
      },
      onCancel: () {
        cancelled = true;
        timer?.cancel();
      },
    );
    return controller.stream;
  }

  List<T> _list<T>(dynamic data, T Function(Map<String, dynamic>) parse) {
    if (data is! List) return [];
    return data.whereType<Map>().map((item) => parse(Map<String, dynamic>.from(item))).toList();
  }

  Map<String, double> _doubleMap(dynamic data) {
    if (data is! Map) return {};
    final result = <String, double>{};
    data.forEach((key, value) {
      result[key.toString()] = (value is num) ? value.toDouble() : double.tryParse('$value') ?? 0;
    });
    return result;
  }

  // ==================== EQUIPOS ====================

  @override
  Stream<List<Team>> getUserTeams(String userId) {
    return _poll(() async {
      final data = await _api.get('/api/teams');
      return _list(data, Team.fromMap);
    });
  }

  @override
  Future<String> createTeam({
    required String nombre,
    required String userId,
    required String userName,
    required String userEmail,
  }) async {
    final data = await _api.post('/api/teams', {'nombre': nombre});
    return data['id'] as String;
  }

  @override
  Future<void> joinTeam({
    required String code,
    required String userId,
    required String userName,
    required String userEmail,
  }) async {
    await _api.post('/api/teams/join', {'code': code});
  }

  @override
  Future<Team?> getTeamById(String teamId) async {
    try {
      final data = await _api.get('/api/teams/$teamId');
      return Team.fromMap(Map<String, dynamic>.from(data));
    } on ApiException catch (error) {
      if (error.statusCode == 404) return null;
      rethrow;
    }
  }

  @override
  Stream<Team?> getTeamStream(String teamId) {
    return _poll(() => getTeamById(teamId));
  }

  @override
  Stream<List<TeamMember>> getTeamMembers(String teamId) {
    return _poll(() async => getTeamMembersOnce(teamId));
  }

  @override
  Future<List<TeamMember>> getTeamMembersOnce(String teamId) async {
    final data = await _api.get('/api/teams/$teamId/members');
    return _list(data, TeamMember.fromMap);
  }

  @override
  Future<String> getUserRole(String teamId, String userId) async {
    try {
      final data = await _api.get('/api/teams/$teamId/members/$userId/role');
      return (data['rol'] ?? 'jugador').toString();
    } catch (_) {
      return 'jugador';
    }
  }

  @override
  Future<String> generateNewInvitationCode(String teamId) async {
    final data = await _api.post('/api/teams/$teamId/new-invite');
    return data['code'] as String;
  }

  @override
  Future<void> toggleAcceptingMembers(String teamId, bool accepting) async {
    await _api.post('/api/teams/$teamId/accepting-members', {'accepting': accepting});
  }

  @override
  Future<void> updateMemberRole({
    required String teamId,
    required String userId,
    required String newRole,
  }) async {
    await _api.patch('/api/teams/$teamId/members/$userId', {'rol': newRole});
  }

  @override
  Future<void> leaveTeam({
    required String teamId,
    required String userId,
    required String userName,
  }) async {
    await _api.post('/api/teams/$teamId/leave');
  }

  @override
  Future<void> kickPlayer({
    required String teamId,
    required String userId,
    required String userName,
  }) async {
    await _api.post('/api/teams/$teamId/kick', {'userId': userId});
  }

  // ==================== SANCIONES ====================

  @override
  Stream<List<Sanction>> getTeamSanctions(String teamId) {
    return _poll(() async {
      final data = await _api.get('/api/teams/$teamId/sanctions');
      return _list(data, Sanction.fromMap);
    });
  }

  @override
  Future<String> createSanction({
    required String teamId,
    required String nombre,
    required double monto,
    String? descripcionIncremento,
    bool tieneMultiplicador = false,
    String? unidadMultiplicador,
    double? valorMultiplicador,
  }) async {
    final data = await _api.post('/api/teams/$teamId/sanctions', {
      'nombre': nombre,
      'monto': monto,
      'descripcionIncremento': descripcionIncremento,
      'tieneMultiplicador': tieneMultiplicador,
      'unidadMultiplicador': unidadMultiplicador,
      'valorMultiplicador': valorMultiplicador,
    });
    return data['id'] as String;
  }

  @override
  Future<void> updateSanction({
    required String sanctionId,
    required String nombre,
    required double monto,
    String? descripcionIncremento,
  }) async {
    await _api.patch('/api/sanctions/$sanctionId', {
      'nombre': nombre,
      'monto': monto,
      'descripcionIncremento': descripcionIncremento,
    });
  }

  @override
  Future<void> deleteSanction(String sanctionId) async {
    await _api.delete('/api/sanctions/$sanctionId');
  }

  // ==================== JUGADORES TEMPORALES ====================

  @override
  Stream<List<TempPlayer>> getTempPlayers(String teamId) {
    return _poll(() async {
      final data = await _api.get('/api/teams/$teamId/temp-players');
      return _list(data, TempPlayer.fromMap);
    });
  }

  @override
  Future<String> createTempPlayer({
    required String teamId,
    required String nombre,
    required String apellido,
  }) async {
    final data = await _api.post('/api/teams/$teamId/temp-players', {
      'nombre': nombre,
      'apellido': apellido,
    });
    return data['id'] as String;
  }

  @override
  Future<void> deleteTempPlayer(String tempPlayerId) async {
    await _api.delete('/api/temp-players/$tempPlayerId');
  }

  @override
  Future<void> linkTempPlayerToUser({
    required String tempPlayerId,
    required String userId,
    required String userName,
  }) async {
    await _api.post('/api/temp-players/$tempPlayerId/link', {
      'userId': userId,
      'userName': userName,
    });
  }

  // ==================== MULTAS ====================

  @override
  Stream<List<Fine>> getTeamFines(String teamId, {String? estado}) {
    return _poll(() async {
      final data = await _api.get('/api/teams/$teamId/fines', query: {'estado': estado});
      return _list(data, Fine.fromMap);
    });
  }

  @override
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
  }) async {
    final data = await _api.post('/api/teams/$teamId/fines', {
      'jugadorId': jugadorId,
      'tempPlayerId': tempPlayerId,
      'sancionId': sancionId,
      'monto': monto,
      'notas': notas,
      'creadoPor': creadoPor,
      'jugadorName': jugadorName,
      'sancionName': sancionName,
      'cantidadMultiplicador': cantidadMultiplicador,
      'detalleCalculo': detalleCalculo,
    });
    return data['id'] as String;
  }

  @override
  Future<void> deleteFine(String fineId, String teamId) async {
    await _api.delete('/api/fines/$fineId');
  }

  @override
  Future<Fine?> getFineById(String fineId) async {
    try {
      final data = await _api.get('/api/fines/$fineId');
      return Fine.fromMap(Map<String, dynamic>.from(data));
    } on ApiException catch (error) {
      if (error.statusCode == 404) return null;
      rethrow;
    }
  }

  @override
  Stream<List<Fine>> getPlayerFines(String teamId, String jugadorId) {
    return _poll(() async {
      final data = await _api.get('/api/teams/$teamId/players/$jugadorId/fines');
      return _list(data, Fine.fromMap);
    });
  }

  @override
  Future<Map<String, double>> getPlayerStats(String teamId, String jugadorId) async {
    try {
      final data = await _api.get('/api/teams/$teamId/players/$jugadorId/stats');
      return _doubleMap(data);
    } catch (_) {
      return {'totalDeuda': 0, 'totalPagado': 0, 'totalPendiente': 0};
    }
  }

  @override
  Future<Map<String, double>> getTeamStats(String teamId) async {
    try {
      final data = await _api.get('/api/teams/$teamId/stats');
      return _doubleMap(data);
    } catch (_) {
      return {'totalDeuda': 0, 'totalPagado': 0, 'totalPendiente': 0};
    }
  }

  // ==================== PAGOS ====================

  @override
  Stream<List<Payment>> getTeamPayments(String teamId) {
    return _poll(() async {
      final data = await _api.get('/api/teams/$teamId/payments');
      return _list(data, Payment.fromMap);
    });
  }

  @override
  Stream<List<Payment>> getFinePayments(String fineId, String teamId) {
    return _poll(() async {
      final data = await _api.get('/api/teams/$teamId/fines/$fineId/payments');
      return _list(data, Payment.fromMap);
    });
  }

  @override
  Future<void> registerPayment({
    required String fineId,
    required String teamId,
    required String jugadorId,
    required double montoPagado,
    required String registradoPor,
    required String jugadorName,
  }) async {
    await _api.post('/api/fines/$fineId/payments', {
      'montoPagado': montoPagado,
      'jugadorId': jugadorId,
      'registradoPor': registradoPor,
      'jugadorName': jugadorName,
    });
  }

  @override
  Future<void> deletePayment(String paymentId) async {
    await _api.delete('/api/payments/$paymentId');
  }

  // ==================== GASTOS ====================

  @override
  Stream<List<TeamExpense>> getTeamExpenses(String teamId) {
    return _poll(() async => getTeamExpensesOnce(teamId));
  }

  @override
  Future<List<TeamExpense>> getTeamExpensesOnce(String teamId) async {
    final data = await _api.get('/api/teams/$teamId/expenses');
    return _list(data, TeamExpense.fromMap);
  }

  @override
  Future<String> createExpense({
    required String teamId,
    required double monto,
    required String concepto,
    String? descripcion,
    required String registradoPor,
    required String registradoPorNombre,
  }) async {
    final data = await _api.post('/api/teams/$teamId/expenses', {
      'monto': monto,
      'concepto': concepto,
      'descripcion': descripcion,
      'registradoPor': registradoPor,
      'registradoPorNombre': registradoPorNombre,
    });
    return data['id'] as String;
  }

  @override
  Future<void> updateExpense({
    required String expenseId,
    required double monto,
    required String concepto,
    String? descripcion,
  }) async {
    await _api.patch('/api/expenses/$expenseId', {
      'monto': monto,
      'concepto': concepto,
      'descripcion': descripcion,
    });
  }

  @override
  Future<void> deleteExpense(String expenseId) async {
    await _api.delete('/api/expenses/$expenseId');
  }

  @override
  Future<Map<String, double>> getTeamFinancialStats(String teamId) async {
    final data = await _api.get('/api/teams/$teamId/financial-stats');
    return _doubleMap(data);
  }

  // ==================== EXPORTACIÓN / FICHEROS ====================

  @override
  Future<List<Fine>> getAllFinesForExport(String teamId) async {
    final data = await _api.get('/api/teams/$teamId/fines');
    return _list(data, Fine.fromMap);
  }

  @override
  Future<List<Payment>> getAllPaymentsForExport(String teamId) async {
    final data = await _api.get('/api/teams/$teamId/payments');
    return _list(data, Payment.fromMap);
  }

  @override
  Future<Map<String, String>> uploadTeamPhoto(String teamId, Uint8List bytes, {String contentType = 'image/jpeg'}) async {
    final data = await _api.postBytes('/api/teams/$teamId/photo', bytes, contentType: contentType);
    return {
      'url': (data['url'] ?? '').toString(),
      'path': (data['path'] ?? '').toString(),
    };
  }

  @override
  Future<void> deleteTeamPhoto(String teamId) async {
    await _api.delete('/api/teams/$teamId/photo');
  }
}
