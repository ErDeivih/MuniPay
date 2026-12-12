/// Constantes de la aplicación
class AppConstants {
  // ============ CONFIGURACIÓN GENERAL ============
  static const String appName = 'MuniPay';
  static const String appVersion = '1.0.0';
  
  // ============ COLECCIONES FIREBASE ============
  static const String teamsCollection = 'teams';
  static const String usersCollection = 'users';
  static const String teamMembersCollection = 'teamMembers';
  static const String finesCollection = 'fines';
  static const String paymentsCollection = 'payments';
  static const String sanctionsCollection = 'sanctions';
  static const String tempPlayersCollection = 'tempPlayers';
  
  // ============ VALIDACIONES ============
  static const int minPasswordLength = 6;
  static const int maxPasswordLength = 50;
  static const int maxNombreLength = 50;
  static const int maxEmailLength = 100;
  static const int invitationCodeLength = 8;
  static const int maxNotasLength = 500;
  
  static const double minMonto = 0.01;
  static const double maxMonto = 999999.99;
  
  // ============ MENSAJES DE ERROR ============
  static const String errorGenerico = 'Ocurrió un error. Intenta nuevamente.';
  static const String errorConexion = 'Error de conexión. Verifica tu internet.';
  static const String errorNoAutorizado = 'No tienes permisos para realizar esta acción.';
  static const String errorSesionExpirada = 'Tu sesión ha expirado. Inicia sesión nuevamente.';
  static const String errorCamposRequeridos = 'Por favor completa todos los campos requeridos.';
  
  // ============ MENSAJES DE CONFIRMACIÓN ============
  static const String confirmEliminarEquipo = '¿Estás seguro de eliminar este equipo? Esta acción no se puede deshacer.';
  static const String confirmAbandonarEquipo = '¿Deseas abandonar este equipo?';
  static const String confirmEliminarMulta = '¿Eliminar esta multa?';
  static const String confirmEliminarPago = '¿Revertir este pago?';
  static const String confirmEliminarSancion = '¿Eliminar esta sanción del catálogo?';
  static const String confirmEliminarJugadorTemporal = '¿Eliminar este jugador temporal?';
  static const String confirmExpulsarMiembro = '¿Expulsar a este miembro del equipo?';
  static const String confirmDemoteAdmin = '¿Degradar este administrador a jugador?';
  
  // ============ MENSAJES DE ÉXITO ============
  static const String exitoEquipoCreado = 'Equipo creado exitosamente';
  static const String exitoEquipoUnido = 'Te has unido al equipo';
  static const String exitoMultaCreada = 'Multa registrada';
  static const String exitoPagoRegistrado = 'Pago registrado exitosamente';
  static const String exitoSancionCreada = 'Sanción agregada al catálogo';
  static const String exitoCodigoGenerado = 'Nuevo código de invitación generado';
  static const String exitoMiembroExpulsado = 'Miembro expulsado del equipo';
  static const String exitoAbandonoEquipo = 'Has abandonado el equipo';
  
  // ============ ESTADOS DE MULTA ============
  static const String estadoPendiente = 'pendiente';
  static const String estadoParcial = 'parcial';
  static const String estadoPagada = 'pagada';
  
  // ============ ROLES DE EQUIPO ============
  static const String rolAdmin = 'admin';
  static const String rolPlayer = 'player';
  
  // ============ ESTADOS DE MIEMBRO ============
  static const String estadoActivo = 'activo';
  static const String estadoInactivo = 'inactivo';
  
  // ============ LÍMITES Y TIMEOUTS ============
  static const Duration timeoutOperacion = Duration(seconds: 30);
  static const Duration timeoutCarga = Duration(seconds: 10);
  static const int maxIntentosCarga = 3;
  
  // ============ FORMATO DE FECHAS ============
  static const String formatoFechaCorta = 'dd/MM/yyyy';
  static const String formatoFechaLarga = 'dd/MM/yyyy HH:mm';
  static const String formatoHora = 'HH:mm';
  
  // ============ MONEDA ============
  static const String simboloMoneda = '\$';
  static const String codigoMoneda = 'USD';
  static const int decimalesMoneda = 2;
}

/// Rutas de navegación
class AppRoutes {
  static const String splash = '/';
  static const String login = '/login';
  static const String register = '/register';
  static const String emailVerification = '/email-verification';
  static const String teamSelection = '/team-selection';
  static const String home = '/home';
  static const String fines = '/fines';
  static const String payments = '/payments';
  static const String sanctions = '/sanctions';
  static const String members = '/members';
  static const String settings = '/settings';
}

/// Claves para SharedPreferences
class PrefsKeys {
  static const String lastTeamId = 'last_team_id';
  static const String themeMode = 'theme_mode';
  static const String notificationsEnabled = 'notifications_enabled';
  static const String firstTime = 'first_time';
}

/// Assets (imágenes, iconos, etc.)
class AppAssets {
  static const String logoPath = 'assets/logo.png';
  static const String emptyStatePath = 'assets/empty_state.png';
}
