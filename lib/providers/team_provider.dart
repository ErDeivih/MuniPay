import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/repositorio.dart';
import '../services/route_service.dart';
import '../utils/logger.dart';

class TeamProvider with ChangeNotifier {
  final MuniRepository _repo = repositorio;

  Team? _currentTeam;
  String? _userRole;
  List<TeamMember> _teamMembers = [];

  Team? get currentTeam => _currentTeam;
  String? get userRole => _userRole;
  List<TeamMember> get teamMembers => _teamMembers;
  bool get isAdmin => _userRole == 'admin';
  bool get hasTeam => _currentTeam != null;

  void setCurrentTeam(Team team, {bool notify = true}) {
    Logger.team('Estableciendo equipo: ${team.nombre}');
    _currentTeam = team;
    RouteService.saveCurrentRoute('/home', teamId: team.id);
    if (notify) {
      notifyListeners();
    }
  }

  Future<void> loadTeamById(String teamId) async {
    try {
      Logger.team('Cargando equipo por ID: $teamId');
      final team = await _repo.getTeamById(teamId);
      if (team != null) {
        setCurrentTeam(team, notify: false);
        Logger.team('Equipo cargado: ${team.nombre}');
      } else {
        Logger.warning('Equipo no encontrado: $teamId', 'TEAM');
      }
    } catch (e) {
      Logger.error('Error cargando equipo por ID', error: e, tag: 'TEAM');
    }
  }

  Future<void> loadUserRole(String userId, {bool notify = true}) async {
    if (_currentTeam == null) {
      Logger.warning('No hay equipo actual para cargar rol', 'TEAM');
      return;
    }
    try {
      _userRole = await _repo.getUserRole(_currentTeam!.id, userId);
      if (notify) notifyListeners();
    } catch (e) {
      Logger.error('Error cargando rol de usuario', error: e, tag: 'TEAM');
    }
  }

  void listenToTeamMembers() {
    if (_currentTeam == null) {
      Logger.warning('No hay equipo actual para escuchar miembros', 'TEAM');
      return;
    }
    try {
      _repo.getTeamMembers(_currentTeam!.id).listen(
        (members) {
          _teamMembers = members;
          notifyListeners();
        },
        onError: (error) {
          Logger.error('Error escuchando miembros', error: error, tag: 'TEAM');
        },
      );
    } catch (e) {
      Logger.error('Error configurando escucha de miembros', error: e, tag: 'TEAM');
    }
  }

  Future<String> createTeam({
    required String nombre,
    required String userId,
    required String userName,
    required String userEmail,
  }) async {
    try {
      return await _repo.createTeam(
        nombre: nombre,
        userId: userId,
        userName: userName,
        userEmail: userEmail,
      );
    } catch (e) {
      Logger.error('Error creando equipo', error: e, tag: 'TEAM');
      rethrow;
    }
  }

  Future<void> joinTeam({
    required String code,
    required String userId,
    required String userName,
    required String userEmail,
  }) async {
    await _repo.joinTeam(
      code: code,
      userId: userId,
      userName: userName,
      userEmail: userEmail,
    );
  }

  Stream<List<Team>> getUserTeams(String userId) {
    return _repo.getUserTeams(userId);
  }

  Future<String> generateNewInvitationCode() async {
    if (_currentTeam == null) throw Exception('No hay equipo seleccionado');
    return _repo.generateNewInvitationCode(_currentTeam!.id);
  }

  Future<void> updateMemberRole({
    required String userId,
    required String newRole,
  }) async {
    if (_currentTeam == null) throw Exception('No hay equipo seleccionado');
    await _repo.updateMemberRole(
      teamId: _currentTeam!.id,
      userId: userId,
      newRole: newRole,
    );
  }

  Future<void> kickPlayer({
    required String userId,
    required String userName,
  }) async {
    if (_currentTeam == null) throw Exception('No hay equipo seleccionado');
    await _repo.kickPlayer(
      teamId: _currentTeam!.id,
      userId: userId,
      userName: userName,
    );
  }

  void refresh() {
    notifyListeners();
  }

  void clearTeam() {
    _currentTeam = null;
    _userRole = null;
    _teamMembers = [];
    notifyListeners();
  }
}
