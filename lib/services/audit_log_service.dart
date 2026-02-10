import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/models.dart';
import '../utils/logger.dart';

class AuditLogService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Registrar una acción de auditoría
  Future<void> logAction({
    required String teamId,
    required String userId,
    required String userName,
    required String actionType, // 'create', 'update', 'delete'
    required String entityType, // 'fine', 'payment', 'expense', 'team', 'member'
    required String entityId,
    String? entityName,
    Map<String, dynamic>? dataBefore,
    Map<String, dynamic>? dataAfter,
    String? description,
  }) async {
    try {
      Logger.debug(
        'Registrando auditoría: $actionType $entityType por $userName',
        'AUDIT',
      );

      final log = AuditLog(
        id: '', // Se asignará automáticamente
        teamId: teamId,
        userId: userId,
        userName: userName,
        actionType: actionType,
        entityType: entityType,
        entityId: entityId,
        entityName: entityName,
        dataBefore: dataBefore,
        dataAfter: dataAfter,
        description: description,
        timestamp: DateTime.now(),
      );

      await _firestore.collection('auditLogs').add(log.toFirestore());

      Logger.debug('Auditoría registrada correctamente', 'AUDIT');
    } catch (e) {
      // No lanzar error, solo loguear (los logs no deben romper funcionalidad)
      Logger.error('Error al registrar auditoría: $e', tag: 'AUDIT');
    }
  }

  // Obtener logs de un equipo con paginación
  Stream<List<AuditLog>> getTeamLogs({
    required String teamId,
    int limit = 50,
    String? filterEntityType,
    String? filterActionType,
  }) {
    Logger.debug('Obteniendo logs del equipo: $teamId', 'AUDIT');

    // Query básico solo con teamId y timestamp (requiere solo 1 índice simple)
    return _firestore
        .collection('auditLogs')
        .where('teamId', isEqualTo: teamId)
        .orderBy('timestamp', descending: true)
        .limit(limit * 2) // Traer más para filtrar en memoria
        .snapshots()
        .map((snapshot) {
      // Convertir a objetos
      var logs = snapshot.docs.map((doc) => AuditLog.fromFirestore(doc)).toList();

      // Filtrar en memoria (evita necesidad de índices compuestos)
      if (filterEntityType != null) {
        logs = logs.where((log) => log.entityType == filterEntityType).toList();
      }
      if (filterActionType != null) {
        logs = logs.where((log) => log.actionType == filterActionType).toList();
      }

      // Aplicar límite después de filtrar
      return logs.take(limit).toList();
    });
  }

  // Buscar logs por entidad específica
  Stream<List<AuditLog>> getEntityLogs({
    required String teamId,
    required String entityId,
  }) {
    Logger.debug('Obteniendo logs de entidad: $entityId', 'AUDIT');

    return _firestore
        .collection('auditLogs')
        .where('teamId', isEqualTo: teamId)
        .where('entityId', isEqualTo: entityId)
        .orderBy('timestamp', descending: true)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) => AuditLog.fromFirestore(doc)).toList();
    });
  }

  // Buscar logs por usuario
  Stream<List<AuditLog>> getUserLogs({
    required String teamId,
    required String userId,
    int limit = 50,
  }) {
    Logger.debug('Obteniendo logs de usuario: $userId', 'AUDIT');

    return _firestore
        .collection('auditLogs')
        .where('teamId', isEqualTo: teamId)
        .where('userId', isEqualTo: userId)
        .orderBy('timestamp', descending: true)
        .limit(limit)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) => AuditLog.fromFirestore(doc)).toList();
    });
  }

  // Obtener logs recientes (últimas 24 horas)
  Stream<List<AuditLog>> getRecentLogs({
    required String teamId,
    int hours = 24,
  }) {
    Logger.debug('Obteniendo logs recientes ($hours horas)', 'AUDIT');

    final cutoffTime = DateTime.now().subtract(Duration(hours: hours));

    return _firestore
        .collection('auditLogs')
        .where('teamId', isEqualTo: teamId)
        .where('timestamp', isGreaterThan: Timestamp.fromDate(cutoffTime))
        .orderBy('timestamp', descending: true)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) => AuditLog.fromFirestore(doc)).toList();
    });
  }

  // Limpiar logs antiguos (opcional, para gestión de datos)
  Future<void> deleteOldLogs({
    required String teamId,
    int daysToKeep = 90,
  }) async {
    try {
      Logger.debug('Eliminando logs antiguos (>$daysToKeep días)', 'AUDIT');

      final cutoffTime = DateTime.now().subtract(Duration(days: daysToKeep));

      final snapshot = await _firestore
          .collection('auditLogs')
          .where('teamId', isEqualTo: teamId)
          .where('timestamp', isLessThan: Timestamp.fromDate(cutoffTime))
          .get();

      // Eliminar en lotes de 500 (límite de Firestore)
      for (var i = 0; i < snapshot.docs.length; i += 500) {
        final batch = _firestore.batch();
        final end = (i + 500 < snapshot.docs.length)
            ? i + 500
            : snapshot.docs.length;

        for (var j = i; j < end; j++) {
          batch.delete(snapshot.docs[j].reference);
        }

        await batch.commit();
      }

      Logger.debug(
        'Eliminados ${snapshot.docs.length} logs antiguos',
        'AUDIT',
      );
    } catch (e) {
      Logger.error('Error al eliminar logs antiguos: $e', tag: 'AUDIT');
      rethrow;
    }
  }

  // Generar descripción automática de la acción
  static String generateDescription({
    required String actionType,
    required String entityType,
    String? entityName,
    Map<String, dynamic>? dataBefore,
    Map<String, dynamic>? dataAfter,
  }) {
    final name = entityName ?? 'elemento';

    switch (actionType) {
      case 'create':
        if (entityType == 'fine') {
          final monto = dataAfter?['monto'] ?? 0;
          final sancion = dataAfter?['sancionName'] ?? 'sanción';
          return 'Creó multa de $monto€ por "$sancion" a $name';
        } else if (entityType == 'payment') {
          final monto = dataAfter?['montoPagado'] ?? 0;
          return 'Registró pago de $monto€ de $name';
        } else if (entityType == 'expense') {
          final monto = dataAfter?['monto'] ?? 0;
          final concepto = dataAfter?['concepto'] ?? 'gasto';
          return 'Registró gasto de $monto€ en "$concepto"';
        } else if (entityType == 'member') {
          return 'Añadió a $name al equipo';
        }
        return 'Creó $entityType: $name';

      case 'update':
        if (entityType == 'fine' && dataBefore != null && dataAfter != null) {
          final changes = <String>[];
          if (dataBefore['monto'] != dataAfter['monto']) {
            changes.add(
                'monto: ${dataBefore['monto']}€ → ${dataAfter['monto']}€');
          }
          if (dataBefore['sancionName'] != dataAfter['sancionName']) {
            changes.add(
                'sanción: "${dataBefore['sancionName']}" → "${dataAfter['sancionName']}"');
          }
          if (dataBefore['isPaid'] != dataAfter['isPaid']) {
            final estado =
                dataAfter['isPaid'] == true ? 'pagada' : 'pendiente';
            changes.add('estado: $estado');
          }
          if (changes.isNotEmpty) {
            return 'Editó multa de $name: ${changes.join(", ")}';
          }
        } else if (entityType == 'team' &&
            dataBefore != null &&
            dataAfter != null) {
          final changes = <String>[];
          if (dataBefore['nombre'] != dataAfter['nombre']) {
            changes.add(
                'nombre: "${dataBefore['nombre']}" → "${dataAfter['nombre']}"');
          }
          if (dataBefore['jugadoresVerGraficas'] !=
              dataAfter['jugadoresVerGraficas']) {
            final estado = dataAfter['jugadoresVerGraficas'] == true
                ? 'activado'
                : 'desactivado';
            changes.add('gráficas para jugadores: $estado');
          }
          if (changes.isNotEmpty) {
            return 'Editó configuración: ${changes.join(", ")}';
          }
        }
        return 'Editó $entityType: $name';

      case 'delete':
        if (entityType == 'fine') {
          final monto = dataBefore?['monto'] ?? 0;
          return 'Eliminó multa de $monto€ de $name';
        } else if (entityType == 'payment') {
          final monto = dataBefore?['montoPagado'] ?? 0;
          return 'Eliminó pago de $monto€ de $name';
        } else if (entityType == 'expense') {
          final monto = dataBefore?['monto'] ?? 0;
          return 'Eliminó gasto de $monto€';
        } else if (entityType == 'member') {
          return 'Eliminó a $name del equipo';
        }
        return 'Eliminó $entityType: $name';

      default:
        return 'Realizó acción en $entityType: $name';
    }
  }
}
