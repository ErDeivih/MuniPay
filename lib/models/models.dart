DateTime _parseDate(dynamic value) {
  if (value is DateTime) return value;
  if (value is String) return DateTime.tryParse(value)?.toLocal() ?? DateTime.now();
  if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
  return DateTime.now();
}

double _parseDouble(dynamic value, [double fallback = 0]) {
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value) ?? fallback;
  return fallback;
}

double? _parseNullableDouble(dynamic value) {
  if (value == null) return null;
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value);
  return null;
}

String _str(dynamic value) => value == null ? '' : value.toString();
String? _nullableStr(dynamic value) {
  if (value == null) return null;
  final text = value.toString();
  return text.isEmpty ? null : text;
}

class UserProfile {
  final String id;
  final String nombre;
  final String apellido;
  final String email;
  final String? usuario;
  final String? photoURL;
  final DateTime createdAt;

  UserProfile({
    required this.id,
    required this.nombre,
    required this.apellido,
    required this.email,
    this.usuario,
    this.photoURL,
    required this.createdAt,
  });

  factory UserProfile.fromMap(Map<String, dynamic> data) {
    return UserProfile(
      id: _str(data['id']),
      nombre: _str(data['nombre']),
      apellido: _str(data['apellido']),
      email: _str(data['email']),
      usuario: _nullableStr(data['usuario']),
      photoURL: _nullableStr(data['photoURL']),
      createdAt: _parseDate(data['createdAt']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'nombre': nombre,
      'apellido': apellido,
      'email': email,
      'usuario': usuario,
      'photoURL': photoURL,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  String get nombreCompleto => '$nombre $apellido'.trim();
}

class Team {
  final String id;
  final String nombre;
  final String creadoPor;
  final DateTime createdAt;
  final String? invitationCode;
  final bool invitationActive;
  final bool acceptingMembers;
  final String? photoUrl;
  final String? photoPath;

  Team({
    required this.id,
    required this.nombre,
    required this.creadoPor,
    required this.createdAt,
    this.invitationCode,
    this.invitationActive = true,
    this.acceptingMembers = true,
    this.photoUrl,
    this.photoPath,
  });

  factory Team.fromMap(Map<String, dynamic> data) {
    return Team(
      id: _str(data['id']),
      nombre: _str(data['nombre']),
      creadoPor: _str(data['creadoPor']),
      createdAt: _parseDate(data['createdAt']),
      invitationCode: _nullableStr(data['invitationCode']),
      invitationActive: data['invitationActive'] ?? true,
      acceptingMembers: data['acceptingMembers'] ?? true,
      photoUrl: _nullableStr(data['photoUrl']),
      photoPath: _nullableStr(data['photoPath']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'nombre': nombre,
      'creadoPor': creadoPor,
      'createdAt': createdAt.toIso8601String(),
      'invitationCode': invitationCode,
      'invitationActive': invitationActive,
      'acceptingMembers': acceptingMembers,
      'photoUrl': photoUrl,
      'photoPath': photoPath,
    };
  }
}

class TeamMember {
  final String id;
  final String teamId;
  final String userId;
  final String rol;
  final String estado;
  final DateTime joinedAt;
  final String userName;
  final String userEmail;
  final String? userPhotoURL;

  TeamMember({
    required this.id,
    required this.teamId,
    required this.userId,
    required this.rol,
    required this.estado,
    required this.joinedAt,
    required this.userName,
    required this.userEmail,
    this.userPhotoURL,
  });

  factory TeamMember.fromMap(Map<String, dynamic> data) {
    return TeamMember(
      id: _str(data['id']),
      teamId: _str(data['teamId']),
      userId: _str(data['userId']),
      rol: _str(data['rol']).isEmpty ? 'jugador' : _str(data['rol']),
      estado: _str(data['estado']).isEmpty ? 'activo' : _str(data['estado']),
      joinedAt: _parseDate(data['joinedAt']),
      userName: _str(data['userName']),
      userEmail: _str(data['userEmail']),
      userPhotoURL: _nullableStr(data['userPhotoURL']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'teamId': teamId,
      'userId': userId,
      'rol': rol,
      'estado': estado,
      'joinedAt': joinedAt.toIso8601String(),
      'userName': userName,
      'userEmail': userEmail,
      'userPhotoURL': userPhotoURL,
    };
  }

  bool get isAdmin => rol == 'admin';
  bool get isActive => estado == 'activo';
}

class Sanction {
  final String id;
  final String teamId;
  final String nombre;
  final double monto;
  final String? descripcionIncremento;
  final DateTime createdAt;
  final bool tieneMultiplicador;
  final String? unidadMultiplicador;
  final double? valorMultiplicador;

  Sanction({
    required this.id,
    required this.teamId,
    required this.nombre,
    required this.monto,
    this.descripcionIncremento,
    required this.createdAt,
    this.tieneMultiplicador = false,
    this.unidadMultiplicador,
    this.valorMultiplicador,
  });

  factory Sanction.fromMap(Map<String, dynamic> data) {
    return Sanction(
      id: _str(data['id']),
      teamId: _str(data['teamId']),
      nombre: _str(data['nombre']),
      monto: _parseDouble(data['monto']),
      descripcionIncremento: _nullableStr(data['descripcionIncremento']),
      createdAt: _parseDate(data['createdAt']),
      tieneMultiplicador: data['tieneMultiplicador'] ?? false,
      unidadMultiplicador: _nullableStr(data['unidadMultiplicador']),
      valorMultiplicador: _parseNullableDouble(data['valorMultiplicador']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'teamId': teamId,
      'nombre': nombre,
      'monto': monto,
      'descripcionIncremento': descripcionIncremento,
      'createdAt': createdAt.toIso8601String(),
      'tieneMultiplicador': tieneMultiplicador,
      'unidadMultiplicador': unidadMultiplicador,
      'valorMultiplicador': valorMultiplicador,
    };
  }

  String get formatoCompleto {
    if (!tieneMultiplicador) {
      return '\$$monto';
    }
    return '\$${monto.toStringAsFixed(2)} + \$${valorMultiplicador?.toStringAsFixed(2)}/$unidadMultiplicador';
  }
}

class TempPlayer {
  final String id;
  final String teamId;
  final String nombre;
  final String apellido;
  final String? originalUserId;
  final DateTime createdAt;

  TempPlayer({
    required this.id,
    required this.teamId,
    required this.nombre,
    required this.apellido,
    this.originalUserId,
    required this.createdAt,
  });

  factory TempPlayer.fromMap(Map<String, dynamic> data) {
    return TempPlayer(
      id: _str(data['id']),
      teamId: _str(data['teamId']),
      nombre: _str(data['nombre']),
      apellido: _str(data['apellido']),
      originalUserId: _nullableStr(data['originalUserId']),
      createdAt: _parseDate(data['createdAt']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'teamId': teamId,
      'nombre': nombre,
      'apellido': apellido,
      'originalUserId': originalUserId,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  String get nombreCompleto => '$nombre $apellido'.trim();
}

class Fine {
  final String id;
  final String teamId;
  final String? jugadorId;
  final String? tempPlayerId;
  final String? sancionId;
  final double monto;
  final double montoPagado;
  final double montoPendiente;
  final String estado;
  final String? notas;
  final DateTime createdAt;
  final String creadoPor;
  final String jugadorName;
  final String sancionName;
  final double? cantidadMultiplicador;
  final String? detalleCalculo;

  Fine({
    required this.id,
    required this.teamId,
    this.jugadorId,
    this.tempPlayerId,
    this.sancionId,
    required this.monto,
    this.montoPagado = 0,
    required this.montoPendiente,
    required this.estado,
    this.notas,
    required this.createdAt,
    required this.creadoPor,
    this.jugadorName = '',
    this.sancionName = '',
    this.cantidadMultiplicador,
    this.detalleCalculo,
  });

  factory Fine.fromMap(Map<String, dynamic> data) {
    return Fine(
      id: _str(data['id']),
      teamId: _str(data['teamId']),
      jugadorId: _nullableStr(data['jugadorId']),
      tempPlayerId: _nullableStr(data['tempPlayerId']),
      sancionId: _nullableStr(data['sancionId']),
      monto: _parseDouble(data['monto']),
      montoPagado: _parseDouble(data['montoPagado']),
      montoPendiente: _parseDouble(data['montoPendiente']),
      estado: _str(data['estado']).isEmpty ? 'pendiente' : _str(data['estado']),
      notas: _nullableStr(data['notas']),
      createdAt: _parseDate(data['createdAt']),
      creadoPor: _str(data['creadoPor']),
      jugadorName: _str(data['jugadorName']),
      sancionName: _str(data['sancionName']),
      cantidadMultiplicador: _parseNullableDouble(data['cantidadMultiplicador']),
      detalleCalculo: _nullableStr(data['detalleCalculo']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'teamId': teamId,
      'jugadorId': jugadorId,
      'tempPlayerId': tempPlayerId,
      'sancionId': sancionId,
      'monto': monto,
      'montoPagado': montoPagado,
      'montoPendiente': montoPendiente,
      'estado': estado,
      'notas': notas,
      'createdAt': createdAt.toIso8601String(),
      'creadoPor': creadoPor,
      'jugadorName': jugadorName,
      'sancionName': sancionName,
      'cantidadMultiplicador': cantidadMultiplicador,
      'detalleCalculo': detalleCalculo,
    };
  }

  bool get isPendiente => estado == 'pendiente';
  bool get isPagada => estado == 'pagada';
}

class Payment {
  final String id;
  final String fineId;
  final String teamId;
  final String jugadorId;
  final double montoPagado;
  final DateTime fechaPago;
  final String registradoPor;
  final String? notas;
  final String jugadorName;

  Payment({
    required this.id,
    required this.fineId,
    required this.teamId,
    required this.jugadorId,
    required this.montoPagado,
    required this.fechaPago,
    required this.registradoPor,
    this.notas,
    this.jugadorName = '',
  });

  factory Payment.fromMap(Map<String, dynamic> data) {
    return Payment(
      id: _str(data['id']),
      fineId: _str(data['fineId']),
      teamId: _str(data['teamId']),
      jugadorId: _str(data['jugadorId']),
      montoPagado: _parseDouble(data['montoPagado']),
      fechaPago: _parseDate(data['fechaPago']),
      registradoPor: _str(data['registradoPor']),
      notas: _nullableStr(data['notas']),
      jugadorName: _str(data['jugadorName']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'fineId': fineId,
      'teamId': teamId,
      'jugadorId': jugadorId,
      'montoPagado': montoPagado,
      'fechaPago': fechaPago.toIso8601String(),
      'registradoPor': registradoPor,
      'notas': notas,
      'jugadorName': jugadorName,
    };
  }
}

class TeamExpense {
  final String id;
  final String teamId;
  final double monto;
  final String concepto;
  final String? descripcion;
  final DateTime fecha;
  final String registradoPor;
  final String registradoPorNombre;

  TeamExpense({
    required this.id,
    required this.teamId,
    required this.monto,
    required this.concepto,
    this.descripcion,
    required this.fecha,
    required this.registradoPor,
    required this.registradoPorNombre,
  });

  factory TeamExpense.fromMap(Map<String, dynamic> data) {
    return TeamExpense(
      id: _str(data['id']),
      teamId: _str(data['teamId']),
      monto: _parseDouble(data['monto']),
      concepto: _str(data['concepto']),
      descripcion: _nullableStr(data['descripcion']),
      fecha: _parseDate(data['fecha']),
      registradoPor: _str(data['registradoPor']),
      registradoPorNombre: _str(data['registradoPorNombre']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'teamId': teamId,
      'monto': monto,
      'concepto': concepto,
      'descripcion': descripcion,
      'fecha': fecha.toIso8601String(),
      'registradoPor': registradoPor,
      'registradoPorNombre': registradoPorNombre,
    };
  }
}
