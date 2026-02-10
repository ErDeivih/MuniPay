import 'package:cloud_firestore/cloud_firestore.dart';

class UserProfile {
  final String id;
  final String nombre;
  final String apellido;
  final String email;
  final String? photoURL; // Foto de perfil (Google u otra)
  final DateTime createdAt;

  UserProfile({
    required this.id,
    required this.nombre,
    required this.apellido,
    required this.email,
    this.photoURL,
    required this.createdAt,
  });

  factory UserProfile.fromFirestore(DocumentSnapshot doc) {
    Map<String, dynamic> data = doc.data() as Map<String, dynamic>;
    return UserProfile(
      id: doc.id,
      nombre: data['nombre'] ?? '',
      apellido: data['apellido'] ?? '',
      email: data['email'] ?? '',
      photoURL: data['photoURL'],
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'nombre': nombre,
      'apellido': apellido,
      'email': email,
      'photoURL': photoURL,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }

  String get nombreCompleto => '$nombre $apellido';
}

class Team {
  final String id;
  final String nombre;
  final String creadoPor;
  final DateTime createdAt;
  final String? invitationCode;
  final bool invitationActive;
  final bool acceptingMembers; // Nueva propiedad: permite cerrar equipo
  final bool jugadoresVerGraficas; // Permite que jugadores vean gráficas
  final String? photoUrl; // URL de la foto del equipo en Firebase Storage
  final String? photoPath; // Path en Storage para eliminar

  Team({
    required this.id,
    required this.nombre,
    required this.creadoPor,
    required this.createdAt,
    this.invitationCode,
    this.invitationActive = true,
    this.acceptingMembers = true, // Por defecto acepta miembros
    this.jugadoresVerGraficas = false, // Por defecto solo admins
    this.photoUrl,
    this.photoPath,
  });

  factory Team.fromFirestore(DocumentSnapshot doc) {
    Map<String, dynamic> data = doc.data() as Map<String, dynamic>;
    return Team(
      id: doc.id,
      nombre: data['nombre'] ?? '',
      creadoPor: data['creadoPor'] ?? '',
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      invitationCode: data['invitationCode'],
      invitationActive: data['invitationActive'] ?? true,
      acceptingMembers: data['acceptingMembers'] ?? true,
      jugadoresVerGraficas: data['jugadoresVerGraficas'] ?? false,
      photoUrl: data['photoUrl'],
      photoPath: data['photoPath'],
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'nombre': nombre,
      'creadoPor': creadoPor,
      'createdAt': Timestamp.fromDate(createdAt),
      'invitationCode': invitationCode,
      'invitationActive': invitationActive,
      'acceptingMembers': acceptingMembers,
      'jugadoresVerGraficas': jugadoresVerGraficas,
      'photoUrl': photoUrl,
      'photoPath': photoPath,
    };
  }
}

class TeamMember {
  final String id;
  final String teamId;
  final String userId;
  final String rol; // 'admin' o 'jugador'
  final String estado; // 'activo' o 'inactivo'
  final DateTime joinedAt;
  
  // Datos desnormalizados para consultas eficientes
  final String userName;
  final String userEmail;
  final String? userPhotoURL; // Foto de perfil del usuario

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

  factory TeamMember.fromFirestore(DocumentSnapshot doc) {
    Map<String, dynamic> data = doc.data() as Map<String, dynamic>;
    return TeamMember(
      id: doc.id,
      teamId: data['teamId'] ?? '',
      userId: data['userId'] ?? '',
      rol: data['rol'] ?? 'jugador',
      estado: data['estado'] ?? 'activo',
      joinedAt: (data['joinedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      userName: data['userName'] ?? '',
      userEmail: data['userEmail'] ?? '',
      userPhotoURL: data['userPhotoURL'],
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'teamId': teamId,
      'userId': userId,
      'rol': rol,
      'estado': estado,
      'joinedAt': Timestamp.fromDate(joinedAt),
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
  final double monto; // Ahora es montoBase si tiene multiplicador
  final String? descripcionIncremento;
  final DateTime createdAt;
  
  // Nuevos campos para sistema de modificadores
  final bool tieneMultiplicador;
  final String? unidadMultiplicador; // "minutos", "prendas", "faltas", etc.
  final double? valorMultiplicador; // Costo por unidad (ej: 0.10€/min)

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

  factory Sanction.fromFirestore(DocumentSnapshot doc) {
    Map<String, dynamic> data = doc.data() as Map<String, dynamic>;
    return Sanction(
      id: doc.id,
      teamId: data['teamId'] ?? '',
      nombre: data['nombre'] ?? '',
      monto: (data['monto'] ?? 0).toDouble(),
      descripcionIncremento: data['descripcionIncremento'],
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      tieneMultiplicador: data['tieneMultiplicador'] ?? false,
      unidadMultiplicador: data['unidadMultiplicador'],
      valorMultiplicador: data['valorMultiplicador'] != null 
          ? (data['valorMultiplicador'] as num).toDouble() 
          : null,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'teamId': teamId,
      'nombre': nombre,
      'monto': monto,
      'descripcionIncremento': descripcionIncremento,
      'createdAt': Timestamp.fromDate(createdAt),
      'tieneMultiplicador': tieneMultiplicador,
      'unidadMultiplicador': unidadMultiplicador,
      'valorMultiplicador': valorMultiplicador,
    };
  }
  
  // Helper para mostrar el formato de la sanción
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
  final String? originalUserId; // 🔑 UserID original para identificación confiable
  final DateTime createdAt;

  TempPlayer({
    required this.id,
    required this.teamId,
    required this.nombre,
    required this.apellido,
    this.originalUserId,
    required this.createdAt,
  });

  factory TempPlayer.fromFirestore(DocumentSnapshot doc) {
    Map<String, dynamic> data = doc.data() as Map<String, dynamic>;
    return TempPlayer(
      id: doc.id,
      teamId: data['teamId'] ?? '',
      nombre: data['nombre'] ?? '',
      apellido: data['apellido'] ?? '',
      originalUserId: data['originalUserId'],
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'teamId': teamId,
      'nombre': nombre,
      'apellido': apellido,
      'originalUserId': originalUserId,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }

  String get nombreCompleto => '$nombre $apellido';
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
  final String estado; // 'pendiente', 'parcial', 'pagada'
  final String? notas;
  final DateTime createdAt;
  final String creadoPor;
  
  // Datos desnormalizados para consultas eficientes
  final String jugadorName;
  final String sancionName;
  
  // Campos para sistema de modificadores
  final double? cantidadMultiplicador; // ej: 15 minutos, 2 prendas
  final String? detalleCalculo; // "Base: $0.50 + 15 min × $0.10 = $2.00"
  
  // Campos para sistema de duplicación
  final int vecesDuplicada; // Cuántas veces se ha duplicado (0, 1, 2...)
  final double montoOriginal; // Monto inicial antes de duplicar
  final List<Map<String, dynamic>> historialDuplicaciones; // Registro de cambios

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
    this.vecesDuplicada = 0,
    double? montoOriginal,
    List<Map<String, dynamic>>? historialDuplicaciones,
  })  : montoOriginal = montoOriginal ?? monto,
        historialDuplicaciones = historialDuplicaciones ?? [];

  factory Fine.fromFirestore(DocumentSnapshot doc) {
    Map<String, dynamic> data = doc.data() as Map<String, dynamic>;
    return Fine(
      id: doc.id,
      teamId: data['teamId'] ?? '',
      jugadorId: data['jugadorId'],
      tempPlayerId: data['tempPlayerId'],
      sancionId: data['sancionId'],
      monto: (data['monto'] ?? 0).toDouble(),
      montoPagado: (data['montoPagado'] ?? 0).toDouble(),
      montoPendiente: (data['montoPendiente'] ?? 0).toDouble(),
      estado: data['estado'] ?? 'pendiente',
      notas: data['notas'],
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      creadoPor: data['creadoPor'] ?? '',
      jugadorName: data['jugadorName'] ?? '',
      sancionName: data['sancionName'] ?? '',
      cantidadMultiplicador: data['cantidadMultiplicador'] != null
          ? (data['cantidadMultiplicador'] as num).toDouble()
          : null,
      detalleCalculo: data['detalleCalculo'],
      vecesDuplicada: data['vecesDuplicada'] ?? 0,
      montoOriginal: data['montoOriginal'] != null
          ? (data['montoOriginal'] as num).toDouble()
          : null,
      historialDuplicaciones: data['historialDuplicaciones'] != null
          ? List<Map<String, dynamic>>.from(data['historialDuplicaciones'])
          : null,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'teamId': teamId,
      'jugadorId': jugadorId,
      'tempPlayerId': tempPlayerId,
      'sancionId': sancionId,
      'monto': monto,
      'montoPagado': montoPagado,
      'montoPendiente': montoPendiente,
      'estado': estado,
      'notas': notas,
      'createdAt': Timestamp.fromDate(createdAt),
      'creadoPor': creadoPor,
      'jugadorName': jugadorName,
      'sancionName': sancionName,
      'cantidadMultiplicador': cantidadMultiplicador,
      'detalleCalculo': detalleCalculo,
      'vecesDuplicada': vecesDuplicada,
      'montoOriginal': montoOriginal,
      'historialDuplicaciones': historialDuplicaciones,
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
  
  // Datos desnormalizados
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

  factory Payment.fromFirestore(DocumentSnapshot doc) {
    Map<String, dynamic> data = doc.data() as Map<String, dynamic>;
    return Payment(
      id: doc.id,
      fineId: data['fineId'] ?? '',
      teamId: data['teamId'] ?? '',
      jugadorId: data['jugadorId'] ?? '',
      montoPagado: (data['montoPagado'] ?? 0).toDouble(),
      fechaPago: (data['fechaPago'] as Timestamp?)?.toDate() ?? DateTime.now(),
      registradoPor: data['registradoPor'] ?? '',
      notas: data['notas'],
      jugadorName: data['jugadorName'] ?? '',
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'fineId': fineId,
      'teamId': teamId,
      'jugadorId': jugadorId,
      'montoPagado': montoPagado,
      'fechaPago': Timestamp.fromDate(fechaPago),
      'registradoPor': registradoPor,
      'notas': notas,
      'jugadorName': jugadorName,
    };
  }
}

// Modelo para gastos del equipo (balones, cenas, material, etc.)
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

  factory TeamExpense.fromFirestore(DocumentSnapshot doc) {
    Map<String, dynamic> data = doc.data() as Map<String, dynamic>;
    return TeamExpense(
      id: doc.id,
      teamId: data['teamId'] ?? '',
      monto: (data['monto'] ?? 0).toDouble(),
      concepto: data['concepto'] ?? '',
      descripcion: data['descripcion'],
      fecha: (data['fecha'] as Timestamp?)?.toDate() ?? DateTime.now(),
      registradoPor: data['registradoPor'] ?? '',
      registradoPorNombre: data['registradoPorNombre'] ?? '',
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'teamId': teamId,
      'monto': monto,
      'concepto': concepto,
      'descripcion': descripcion,
      'fecha': Timestamp.fromDate(fecha),
      'registradoPor': registradoPor,
      'registradoPorNombre': registradoPorNombre,
    };
  }
}

// Modelo para registros de auditoría (logs de acciones de admins)
class AuditLog {
  final String id;
  final String teamId;
  final String userId; // ID del usuario que realizó la acción
  final String userName; // Nombre completo del usuario
  final String actionType; // 'create', 'update', 'delete'
  final String entityType; // 'fine', 'payment', 'expense', 'team', 'member'
  final String entityId; // ID de la entidad afectada
  final String? entityName; // Nombre descriptivo (ej: nombre del jugador)
  final Map<String, dynamic>? dataBefore; // Datos antes del cambio
  final Map<String, dynamic>? dataAfter; // Datos después del cambio
  final String? description; // Descripción legible de la acción
  final DateTime timestamp;

  AuditLog({
    required this.id,
    required this.teamId,
    required this.userId,
    required this.userName,
    required this.actionType,
    required this.entityType,
    required this.entityId,
    this.entityName,
    this.dataBefore,
    this.dataAfter,
    this.description,
    required this.timestamp,
  });

  factory AuditLog.fromFirestore(DocumentSnapshot doc) {
    Map<String, dynamic> data = doc.data() as Map<String, dynamic>;
    return AuditLog(
      id: doc.id,
      teamId: data['teamId'] ?? '',
      userId: data['userId'] ?? '',
      userName: data['userName'] ?? '',
      actionType: data['actionType'] ?? '',
      entityType: data['entityType'] ?? '',
      entityId: data['entityId'] ?? '',
      entityName: data['entityName'],
      dataBefore: data['dataBefore'] as Map<String, dynamic>?,
      dataAfter: data['dataAfter'] as Map<String, dynamic>?,
      description: data['description'],
      timestamp: (data['timestamp'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'teamId': teamId,
      'userId': userId,
      'userName': userName,
      'actionType': actionType,
      'entityType': entityType,
      'entityId': entityId,
      'entityName': entityName,
      'dataBefore': dataBefore,
      'dataAfter': dataAfter,
      'description': description,
      'timestamp': Timestamp.fromDate(timestamp),
    };
  }

  // Helpers para mostrar información legible
  String get actionIcon {
    switch (actionType) {
      case 'create':
        return '➕';
      case 'update':
        return '✏️';
      case 'delete':
        return '🗑️';
      default:
        return '📝';
    }
  }

  String get actionLabel {
    switch (actionType) {
      case 'create':
        return 'Creó';
      case 'update':
        return 'Editó';
      case 'delete':
        return 'Eliminó';
      default:
        return 'Modificó';
    }
  }

  String get entityLabel {
    switch (entityType) {
      case 'fine':
        return 'multa';
      case 'payment':
        return 'pago';
      case 'expense':
        return 'gasto';
      case 'team':
        return 'equipo';
      case 'member':
        return 'miembro';
      default:
        return entityType;
    }
  }
}
