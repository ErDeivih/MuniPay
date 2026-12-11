import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/firestore_service.dart';
import '../services/route_service.dart';
import '../utils/logger.dart';

class TeamProvider with ChangeNotifier {
  final FirestoreService _firestoreService = FirestoreService();
  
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
    // Guardar el teamId para restaurarlo al recargar
    RouteService.saveCurrentRoute('/home', teamId: team.id);
    if (notify) {
      notifyListeners();
    }
  }

  /// Cargar un equipo por su ID (para restaurar al recargar la página)
  Future<void> loadTeamById(String teamId) async {
    try {
      Logger.team('Cargando equipo por ID: $teamId');
      final teamDoc = await _firestoreService.db.collection('teams').doc(teamId).get();
      
      if (teamDoc.exists) {
        final team = Team.fromFirestore(teamDoc);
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
      Logger.team('Cargando rol para usuario $userId');
      _userRole = await _firestoreService.getUserRole(_currentTeam!.id, userId);
      Logger.team('Rol cargado: $_userRole');
      if (_userRole == 'admin') {
        // Equipos anteriores a la colección 'invites': registra su código actual
        await _firestoreService.ensureInvitationLookup(
          _currentTeam!.id,
          _currentTeam!.invitationCode,
        );
      }
      if (notify) {
        notifyListeners();
      }
    } catch (e) {
      Logger.error('Error cargando rol de usuario', error: e, tag: 'TEAM');
      debugPrint('Error loading user role: $e');
    }
  }

  void listenToTeamMembers() {
    if (_currentTeam == null) {
      Logger.warning('No hay equipo actual para escuchar miembros', 'TEAM');
      return;
    }
    
    Logger.team('Iniciando escucha de miembros');
    
    try {
      _firestoreService.getTeamMembers(_currentTeam!.id).listen(
        (members) {
          Logger.debug('${members.length} miembros recibidos', 'TEAM');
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
      Logger.team('Creando equipo: $nombre');
      Logger.debug('userId: $userId, userName: $userName', 'TEAM');

      final result = await _firestoreService.createTeam(
        nombre: nombre,
        userId: userId,
        userName: userName,
        userEmail: userEmail,
      );

      Logger.team('Equipo creado exitosamente, ID: $result');

      return result;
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
    try {
      await _firestoreService.joinTeam(
        code: code,
        userId: userId,
        userName: userName,
        userEmail: userEmail,
      );
    } catch (e) {
      rethrow;
    }
  }

  Stream<List<Team>> getUserTeams(String userId) {
    return _firestoreService.getUserTeams(userId);
  }

  Future<String> generateNewInvitationCode() async {
    if (_currentTeam == null) throw Exception('No hay equipo seleccionado');
    
    try {
      return await _firestoreService.generateNewInvitationCode(_currentTeam!.id);
    } catch (e) {
      rethrow;
    }
  }

  Future<void> updateMemberRole({
    required String userId,
    required String newRole,
  }) async {
    if (_currentTeam == null) throw Exception('No hay equipo seleccionado');
    
    try {
      await _firestoreService.updateMemberRole(
        teamId: _currentTeam!.id,
        userId: userId,
        newRole: newRole,
      );
    } catch (e) {
      rethrow;
    }
  }

  Future<void> kickPlayer({
    required String userId,
    required String userName,
  }) async {
    if (_currentTeam == null) throw Exception('No hay equipo seleccionado');
    
    try {
      await _firestoreService.kickPlayer(
        teamId: _currentTeam!.id,
        userId: userId,
        userName: userName,
      );
    } catch (e) {
      rethrow;
    }
  }

  /// Notifica a los oyentes (p. ej. tras crear o editar gastos desde una pantalla).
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
