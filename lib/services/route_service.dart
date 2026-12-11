import 'package:shared_preferences/shared_preferences.dart';
import '../utils/logger.dart';

class RouteService {
  static const String _lastRouteKey = 'last_route';
  static const String _lastTeamIdKey = 'last_team_id';

  /// Guardar la ruta actual
  static Future<void> saveCurrentRoute(String route, {String? teamId}) async {
    try {
      // shared_preferences usa localStorage en web y el almacén nativo en móvil
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_lastRouteKey, route);
      if (teamId != null) {
        await prefs.setString(_lastTeamIdKey, teamId);
      }
      Logger.debug('Ruta guardada: $route (team: $teamId)', 'ROUTE');
    } catch (e) {
      Logger.error('Error guardando ruta', error: e, tag: 'ROUTE');
    }
  }

  /// Obtener la última ruta guardada
  static Future<Map<String, String?>> getLastRoute() async {
    try {
      String? route;
      String? teamId;
      
      final prefs = await SharedPreferences.getInstance();
      route = prefs.getString(_lastRouteKey);
      teamId = prefs.getString(_lastTeamIdKey);
      
      Logger.debug('Ruta recuperada: $route (team: $teamId)', 'ROUTE');
      return {'route': route, 'teamId': teamId};
    } catch (e) {
      Logger.error('Error obteniendo ruta', error: e, tag: 'ROUTE');
      return {'route': null, 'teamId': null};
    }
  }

  /// Limpiar la ruta guardada (al hacer logout)
  static Future<void> clearRoute() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_lastRouteKey);
      await prefs.remove(_lastTeamIdKey);
      Logger.debug('Ruta limpiada', 'ROUTE');
    } catch (e) {
      Logger.error('Error limpiando ruta', error: e, tag: 'ROUTE');
    }
  }

  /// Determinar si una ruta requiere autenticación
  static bool requiresAuth(String route) {
    return route != '/' && route != '/login';
  }

  /// Determinar si una ruta requiere un equipo seleccionado
  static bool requiresTeam(String route) {
    return route != '/' &&
           route != '/login' &&
           route != '/team-selection' &&
           route != '/email-verification';
  }
}
