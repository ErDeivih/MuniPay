import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:uuid/uuid.dart';
import 'dart:math';
import '../models/models.dart';
import '../utils/logger.dart';
import 'audit_log_service.dart';
import 'stats_aggregation_service.dart';

class FirestoreService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final Random _random = Random();
  final StatsAggregationService _statsService = StatsAggregationService();
  final AuditLogService _auditService = AuditLogService();

  // Getter público para acceder a Firestore desde las pantallas

  FirebaseFirestore get db => _firestore;

  // Helper para obtener info del usuario actual
  Future<Map<String, String>?> _getCurrentUserInfo() async {
    try {
      final user = _auth.currentUser;
      if (user == null) return null;

      final userDoc = await _firestore.collection('users').doc(user.uid).get();
      if (!userDoc.exists) return null;

      final userData = userDoc.data() as Map<String, dynamic>;
      return {
        'userId': user.uid,
        'userName': userData['displayName'] ?? user.email ?? 'Usuario',
      };
    } catch (e) {
      Logger.error('Error obteniendo info de usuario actual', error: e, tag: 'AUDIT');
      return null;
    }
  }

  // ==================== TEAMS ====================

  // Crear equipo
  Future<String> createTeam({
    required String nombre,
    required String userId,
    required String userName,
    required String userEmail,
  }) async {
    try {
      Logger.team('Creando equipo: $nombre');
      Logger.debug('Usuario: $userName ($userEmail)', 'TEAM');

      // Validar parámetros
      if (nombre.trim().isEmpty) {
        throw ArgumentError('Nombre de equipo no puede estar vacío');
      }
      if (userId.trim().isEmpty) {
        throw ArgumentError('userId no puede estar vacío');
      }
      if (userName.trim().isEmpty) {
        throw ArgumentError('userName no puede estar vacío');
      }
      if (userEmail.trim().isEmpty) {
        throw ArgumentError('userEmail no puede estar vacío');
      }

      Logger.debug('Parámetros validados, creando equipo...', 'TEAM');

      // Crear el equipo
      DocumentReference teamRef = await _firestore.collection('teams').add({
        'nombre': nombre,
        'creadoPor': userId,
        'createdAt': FieldValue.serverTimestamp(),
        'invitationCode': _generateInvitationCode(),
        'invitationActive': true,
      });

      Logger.team('Equipo creado con ID: ${teamRef.id}');
      Logger.debug('Creando teamMember: ${teamRef.id}_$userId', 'TEAM');

      // Obtener foto del perfil del usuario
      String? userPhotoURL;
      try {
        final userProfile = await _firestore.collection('users').doc(userId).get();
        if (userProfile.exists) {
          userPhotoURL = userProfile.data()?['photoURL'];
        }
      } catch (e) {
        Logger.warning('No se pudo obtener foto del usuario', 'TEAM');
      }

      // Añadir al creador como admin con ID predictible
      await _firestore.collection('teamMembers').doc('${teamRef.id}_$userId').set({
        'teamId': teamRef.id,
        'userId': userId,
        'rol': 'admin',
        'estado': 'activo',
        'joinedAt': FieldValue.serverTimestamp(),
        'userName': userName,
        'userEmail': userEmail,
        'userPhotoURL': userPhotoURL,
      });

      Logger.team('TeamMember creado exitosamente');
      Logger.team('createTeam completado, ID: ${teamRef.id}');

      return teamRef.id;
    } catch (e) {
      Logger.error('Error creando equipo', error: e, tag: 'TEAM');
      rethrow;
    }
  }

  // Obtener equipos del usuario
  Stream<List<Team>> getUserTeams(String userId) {
    return _firestore
        .collection('teamMembers')
        .where('userId', isEqualTo: userId)
        .where('estado', isEqualTo: 'activo')
        .snapshots()
        .asyncMap((snapshot) async {
      List<Team> teams = [];
      for (var doc in snapshot.docs) {
        String teamId = doc.data()['teamId'];
        DocumentSnapshot teamDoc = await _firestore.collection('teams').doc(teamId).get();
        if (teamDoc.exists) {
          teams.add(Team.fromFirestore(teamDoc));
        }
      }
      return teams;
    });
  }

  // Unirse a equipo con código
  Future<void> joinTeam({
    required String code,
    required String userId,
    required String userName,
    required String userEmail,
  }) async {
    try {
      // Buscar equipo con el código
      QuerySnapshot teamQuery = await _firestore
          .collection('teams')
          .where('invitationCode', isEqualTo: code)
          .where('invitationActive', isEqualTo: true)
          .limit(1)
          .get();

      if (teamQuery.docs.isEmpty) {
        throw Exception('Código de invitación inválido o inactivo');
      }

      String teamId = teamQuery.docs.first.id;
      final teamData = teamQuery.docs.first.data() as Map<String, dynamic>;
      
      // Verificar si el equipo está aceptando nuevos miembros
      final acceptingMembers = teamData['acceptingMembers'] ?? true;
      if (!acceptingMembers) {
        throw Exception('Este equipo no está aceptando nuevos miembros');
      }

      // Verificar si ya es miembro
      QuerySnapshot memberQuery = await _firestore
          .collection('teamMembers')
          .where('teamId', isEqualTo: teamId)
          .where('userId', isEqualTo: userId)
          .limit(1)
          .get();

      if (memberQuery.docs.isNotEmpty) {
        throw Exception('Ya eres miembro de este equipo');
      }

      // Obtener foto del perfil del usuario
      String? userPhotoURL;
      try {
        final userProfile = await _firestore.collection('users').doc(userId).get();
        if (userProfile.exists) {
          userPhotoURL = userProfile.data()?['photoURL'];
        }
      } catch (e) {
        Logger.warning('No se pudo obtener foto del usuario', 'TEAM');
      }

      // Añadir como jugador con ID predictible
      await _firestore.collection('teamMembers').doc('${teamId}_$userId').set({
        'teamId': teamId,
        'userId': userId,
        'rol': 'jugador',
        'estado': 'activo',
        'joinedAt': FieldValue.serverTimestamp(),
        'userName': userName,
        'userEmail': userEmail,
        'userPhotoURL': userPhotoURL,
      });

      Logger.team('✅ Usuario añadido al equipo como jugador');
    } catch (e) {
      rethrow;
    }
  }

  // Obtener miembros del equipo
  Stream<List<TeamMember>> getTeamMembers(String teamId) {
    return _firestore
        .collection('teamMembers')
        .where('teamId', isEqualTo: teamId)
        .where('estado', isEqualTo: 'activo')
        .snapshots()
        .map((snapshot) =>
            snapshot.docs.map((doc) => TeamMember.fromFirestore(doc)).toList());
  }

  // Obtener rol del usuario en el equipo
  Future<String> getUserRole(String teamId, String userId) async {
    try {
      // Usar el ID predictible
      DocumentSnapshot doc = await _firestore
          .collection('teamMembers')
          .doc('${teamId}_$userId')
          .get();

      if (!doc.exists) {
        Logger.warning('No se encontró teamMember para ${teamId}_$userId', 'FIRESTORE');
        return 'jugador';
      }
      
      final data = doc.data() as Map<String, dynamic>;
      final rol = data['rol'] ?? 'jugador';
      
      Logger.debug('Rol encontrado para ${teamId}_$userId: $rol', 'FIRESTORE');
      
      return rol;
    } catch (e) {
      Logger.error('Error obteniendo rol', error: e, tag: 'FIRESTORE');
      return 'jugador';
    }
  }

  // Generar nuevo código de invitación
  Future<String> generateNewInvitationCode(String teamId) async {
    try {
      String newCode = _generateInvitationCode();
      await _firestore.collection('teams').doc(teamId).update({
        'invitationCode': newCode,
        'invitationActive': true,
      });
      return newCode;
    } catch (e) {
      rethrow;
    }
  }

  // Alternar si el equipo acepta nuevos miembros
  Future<void> toggleAcceptingMembers(String teamId, bool accepting) async {
    try {
      await _firestore.collection('teams').doc(teamId).update({
        'acceptingMembers': accepting,
      });
      Logger.team('Equipo ${accepting ? "abierto" : "cerrado"} a nuevos miembros');
    } catch (e) {
      Logger.error('Error cambiando acceptingMembers', error: e, tag: 'TEAM');
      rethrow;
    }
  }

  // Actualizar rol de miembro
  Future<void> updateMemberRole({
    required String teamId,
    required String userId,
    required String newRole,
  }) async {
    try {
      QuerySnapshot query = await _firestore
          .collection('teamMembers')
          .where('teamId', isEqualTo: teamId)
          .where('userId', isEqualTo: userId)
          .limit(1)
          .get();

      if (query.docs.isNotEmpty) {
        final memberData = query.docs.first.data() as Map<String, dynamic>;
        final oldRole = memberData['rol'];
        final memberName = memberData['userName'];
        
        await query.docs.first.reference.update({'rol': newRole});

        // Registrar acción en auditoría
        final changedBy = await _getCurrentUserInfo();
        if (changedBy != null) {
          await _auditService.logAction(
            teamId: teamId,
            userId: changedBy['userId']!,
            userName: changedBy['userName']!,
            actionType: 'update',
            entityType: 'member',
            entityId: userId,
            entityName: memberName,
            dataBefore: {'rol': oldRole},
            dataAfter: {'rol': newRole},
            description: AuditLogService.generateDescription(
              actionType: 'update',
              entityType: 'member',
              entityName: memberName,
              dataBefore: {'rol': oldRole},
              dataAfter: {'rol': newRole},
            ),
          );
        }
      }
    } catch (e) {
      rethrow;
    }
  }

  // Actualizar un campo específico del equipo
  static Future<void> updateTeamField({
    required String teamId,
    required String field,
    required dynamic value,
  }) async {
    try {
      await FirebaseFirestore.instance
          .collection('teams')
          .doc(teamId)
          .update({field: value});
    } catch (e) {
      rethrow;
    }
  }

  // Actualizar userName en todos los equipos del usuario
  Future<void> updateUserNameInAllTeams({
    required String userId,
    required String newUserName,
  }) async {
    try {
      Logger.debug('Actualizando userName en todos los equipos para userId: $userId', 'TEAM');
      
      // Buscar todos los teamMembers del usuario
      final teamMembersQuery = await _firestore
          .collection('teamMembers')
          .where('userId', isEqualTo: userId)
          .get();

      if (teamMembersQuery.docs.isEmpty) {
        Logger.debug('No se encontraron equipos para el usuario', 'TEAM');
        return;
      }

      // Actualizar userName en batch
      final batch = _firestore.batch();
      for (var doc in teamMembersQuery.docs) {
        batch.update(doc.reference, {'userName': newUserName});
      }
      await batch.commit();

      Logger.team('✅ userName actualizado en ${teamMembersQuery.docs.length} equipos');
    } catch (e) {
      Logger.error('Error actualizando userName en equipos', error: e, tag: 'TEAM');
      rethrow;
    }
  }

  // ==================== SANCTIONS ====================

  // Crear sanción
  Future<String> createSanction({
    required String teamId,
    required String nombre,
    required double monto,
    String? descripcionIncremento,
    bool tieneMultiplicador = false,
    String? unidadMultiplicador,
    double? valorMultiplicador,
  }) async {
    try {
      DocumentReference ref = await _firestore.collection('sanctions').add({
        'teamId': teamId,
        'nombre': nombre,
        'monto': monto,
        'descripcionIncremento': descripcionIncremento,
        'tieneMultiplicador': tieneMultiplicador,
        'unidadMultiplicador': unidadMultiplicador,
        'valorMultiplicador': valorMultiplicador,
        'createdAt': FieldValue.serverTimestamp(),
      });
      return ref.id;
    } catch (e) {
      rethrow;
    }
  }

  // Obtener sanciones del equipo
  Stream<List<Sanction>> getTeamSanctions(String teamId) {
    Logger.debug('getTeamSanctions iniciado para teamId: $teamId', 'FIRESTORE');
    
    return _firestore
        .collection('sanctions')
        .where('teamId', isEqualTo: teamId)
        .orderBy('nombre')
        .snapshots()
        .map((snapshot) {
          Logger.debug('${snapshot.docs.length} sanciones encontradas', 'FIRESTORE');
          return snapshot.docs.map((doc) => Sanction.fromFirestore(doc)).toList();
        })
        .handleError((error) {
          Logger.error('Error obteniendo sanciones del equipo', error: error, tag: 'FIRESTORE');
        });
  }

  // Actualizar sanción
  Future<void> updateSanction({
    required String sanctionId,
    required String nombre,
    required double monto,
    String? descripcionIncremento,
    bool? tieneMultiplicador,
    String? unidadMultiplicador,
    double? valorMultiplicador,
  }) async {
    try {
      await _firestore.collection('sanctions').doc(sanctionId).update({
        'nombre': nombre,
        'monto': monto,
        'descripcionIncremento': descripcionIncremento,
        'tieneMultiplicador': tieneMultiplicador ?? false,
        'unidadMultiplicador': unidadMultiplicador,
        'valorMultiplicador': valorMultiplicador,
      });
    } catch (e) {
      rethrow;
    }
  }

  // Eliminar sanción
  Future<void> deleteSanction(String sanctionId) async {
    try {
      await _firestore.collection('sanctions').doc(sanctionId).delete();
    } catch (e) {
      rethrow;
    }
  }

  // Salir del equipo
  Future<void> leaveTeam({
    required String teamId,
    required String userId,
    required String userName,
  }) async {
    try {
      Logger.team('Saliendo del equipo');
      Logger.debug('teamId: $teamId, userId: $userId, userName: $userName', 'TEAM');

      // 1. Obtener todas las multas del usuario en este equipo
      final finesSnapshot = await _firestore
          .collection('fines')
          .where('teamId', isEqualTo: teamId)
          .where('jugadorId', isEqualTo: userId)
          .get();

      Logger.debug('Encontradas ${finesSnapshot.docs.length} multas del usuario', 'TEAM');

      // 2. Obtener todos los pagos del usuario en este equipo
      final paymentsSnapshot = await _firestore
          .collection('payments')
          .where('teamId', isEqualTo: teamId)
          .where('jugadorId', isEqualTo: userId)
          .get();

      Logger.debug('Encontrados ${paymentsSnapshot.docs.length} pagos del usuario', 'TEAM');

      // 3. Buscar si ya existe un jugador temporal con el mismo userId original o nombre
      // Separar nombre y apellido
      final nameParts = userName.split(' ');
      final firstName = nameParts.isNotEmpty ? nameParts[0] : userName;
      final lastName = nameParts.length > 1 ? nameParts.sublist(1).join(' ') : '';

      // Buscar temporal existente (primero por originalUserId, luego por nombre)
      var existingTempPlayers = await _firestore
          .collection('tempPlayers')
          .where('teamId', isEqualTo: teamId)
          .where('originalUserId', isEqualTo: userId)
          .get();

      // Si no se encontró por userId, buscar por nombre (compatibilidad con temporales antiguos)
      if (existingTempPlayers.docs.isEmpty) {
        existingTempPlayers = await _firestore
            .collection('tempPlayers')
            .where('teamId', isEqualTo: teamId)
            .where('nombre', isEqualTo: firstName)
            .where('apellido', isEqualTo: lastName)
            .get();
      }

      DocumentReference tempPlayerRef;
      
      if (existingTempPlayers.docs.isNotEmpty) {
        // Reutilizar el temporal existente
        tempPlayerRef = existingTempPlayers.docs.first.reference;
        
        // Actualizar originalUserId si no existe (temporales antiguos)
        if (!existingTempPlayers.docs.first.data().containsKey('originalUserId')) {
          await tempPlayerRef.update({'originalUserId': userId});
        }
        
        Logger.team('♻️ Reutilizando jugador temporal existente: ${tempPlayerRef.id}');
      } else {
        // Crear nuevo jugador temporal con userId original
        tempPlayerRef = await _firestore.collection('tempPlayers').add({
          'teamId': teamId,
          'nombre': firstName,
          'apellido': lastName,
          'originalUserId': userId,  // 🔑 CLAVE: Guardar userId original
          'createdAt': FieldValue.serverTimestamp(),
          'createdBy': userId,
        });
        Logger.debug('Jugador temporal creado: ${tempPlayerRef.id}', 'TEAM');
      }
      
      // 4. Transferir todas las multas al jugador temporal (si existen)
      if (finesSnapshot.docs.isNotEmpty) {
        Logger.debug('Transfiriendo ${finesSnapshot.docs.length} multas', 'TEAM');
        final finesBatch = _firestore.batch();
        for (var doc in finesSnapshot.docs) {
          final fineData = doc.data() as Map<String, dynamic>;
          final currentName = fineData['jugadorName'] ?? '';
          
          Logger.debug('Multa ${doc.id}: $currentName → $userName', 'TEAM');
          
          finesBatch.update(doc.reference, {
            'tempPlayerId': tempPlayerRef.id,
            'jugadorName': userName,
            'jugadorId': FieldValue.delete(),
          });
        }
        await finesBatch.commit();
        Logger.team('✅ ${finesSnapshot.docs.length} multas transferidas');
      } else {
        Logger.team('Jugador sin multas');
      }

      // 5. Transferir todos los pagos al jugador temporal (si existen)
      if (paymentsSnapshot.docs.isNotEmpty) {
        Logger.debug('Transfiriendo ${paymentsSnapshot.docs.length} pagos', 'TEAM');
        final paymentsBatch = _firestore.batch();
        for (var doc in paymentsSnapshot.docs) {
          final paymentData = doc.data() as Map<String, dynamic>;
          final currentName = paymentData['jugadorName'] ?? '';
          
          Logger.debug('Pago ${doc.id}: $currentName → $userName', 'TEAM');
          
          paymentsBatch.update(doc.reference, {
            'tempPlayerId': tempPlayerRef.id,
            'jugadorName': userName,
            'jugadorId': FieldValue.delete(),
          });
        }
        await paymentsBatch.commit();
        Logger.team('✅ ${paymentsSnapshot.docs.length} pagos transferidos');
      } else {
        Logger.team('Jugador sin pagos');
      }

      if (finesSnapshot.docs.isEmpty && paymentsSnapshot.docs.isEmpty) {
        Logger.team('Jugador temporal creado para historial (sin multas ni pagos)');
      }

      // 6. Verificar si quedan otros miembros y si es admin
      final remainingMembers = await _firestore
          .collection('teamMembers')
          .where('teamId', isEqualTo: teamId)
          .where('estado', isEqualTo: 'activo')
          .get();

      final isLastMember = remainingMembers.docs.length <= 1;

      // Verificar si el usuario actual es admin
      final currentMemberDoc = remainingMembers.docs.firstWhere(
        (doc) => doc.id == '${teamId}_$userId',
        orElse: () => throw Exception('Miembro no encontrado en el equipo'),
      );
      final isAdmin = currentMemberDoc.data()['rol'] == 'admin';

      Logger.debug('Miembros restantes: ${remainingMembers.docs.length}, último: $isLastMember, admin: $isAdmin', 'TEAM');

      // 7. Si es admin, verificar si quedan otros admins
      if (isAdmin) {
        final remainingAdmins = remainingMembers.docs
            .where((doc) => doc.id != '${teamId}_$userId' && doc.data()['rol'] == 'admin')
            .toList();
        
        final isLastAdmin = remainingAdmins.isEmpty;
        
        Logger.debug('Admins restantes: ${remainingAdmins.length}, último admin: $isLastAdmin', 'TEAM');

        // Si es el último admin y hay otros miembros, eliminar el equipo completo
        if (isLastAdmin && !isLastMember) {
          Logger.warning('Último admin abandona con miembros activos - eliminando equipo', 'TEAM');
          await _deleteTeamCompletely(teamId);
          Logger.team('Equipo eliminado completamente (último admin)');
          return; // Salir, ya se eliminó todo
        }
      }

      // 8. Si es el último miembro (admin o no), eliminar el equipo
      if (isLastMember) {
        Logger.team('Último miembro abandona - eliminando equipo completo');
        await _deleteTeamCompletely(teamId);
        Logger.team('Equipo eliminado completamente');
      }

      // 9. Eliminar al usuario del equipo (solo si no se eliminó todo el equipo)
      if (!isLastMember) {
        await _firestore.collection('teamMembers').doc('${teamId}_$userId').delete();
        Logger.team('Usuario eliminado de teamMembers');
      }

      Logger.team('leaveTeam completado exitosamente');
    } catch (e) {
      Logger.error('Error en leaveTeam', error: e, tag: 'TEAM');
      rethrow;
    }
  }

  // Expulsar jugador del equipo (solo admins)
  Future<void> kickPlayer({
    required String teamId,
    required String userId,
    required String userName,
  }) async {
    try {
      Logger.team('Expulsando jugador');
      Logger.debug('teamId: $teamId, userId: $userId, userName: $userName', 'TEAM');

      // 1. Obtener todas las multas del usuario en este equipo
      final finesSnapshot = await _firestore
          .collection('fines')
          .where('teamId', isEqualTo: teamId)
          .where('jugadorId', isEqualTo: userId)
          .get();

      Logger.debug('Encontradas ${finesSnapshot.docs.length} multas del jugador', 'TEAM');

      // 1b. Obtener todos los pagos del usuario en este equipo
      final paymentsSnapshot = await _firestore
          .collection('payments')
          .where('teamId', isEqualTo: teamId)
          .where('jugadorId', isEqualTo: userId)
          .get();

      Logger.debug('Encontrados ${paymentsSnapshot.docs.length} pagos del jugador', 'TEAM');

      // 2. Buscar si ya existe un jugador temporal con el mismo nombre o userId original
      // Separar nombre y apellido
      final nameParts = userName.split(' ');
      final firstName = nameParts.isNotEmpty ? nameParts[0] : userName;
      final lastName = nameParts.length > 1 ? nameParts.sublist(1).join(' ') : '';

      // Buscar temporal existente (primero por originalUserId, luego por nombre)
      var existingTempPlayers = await _firestore
          .collection('tempPlayers')
          .where('teamId', isEqualTo: teamId)
          .where('originalUserId', isEqualTo: userId)
          .get();

      // Si no se encontró por userId, buscar por nombre (compatibilidad con temporales antiguos)
      if (existingTempPlayers.docs.isEmpty) {
        existingTempPlayers = await _firestore
            .collection('tempPlayers')
            .where('teamId', isEqualTo: teamId)
            .where('nombre', isEqualTo: firstName)
            .where('apellido', isEqualTo: lastName)
            .get();
      }

      DocumentReference tempPlayerRef;
      
      if (existingTempPlayers.docs.isNotEmpty) {
        // Reutilizar el temporal existente
        tempPlayerRef = existingTempPlayers.docs.first.reference;
        
        // Actualizar originalUserId si no existe (temporales antiguos)
        if (!existingTempPlayers.docs.first.data().containsKey('originalUserId')) {
          await tempPlayerRef.update({'originalUserId': userId});
        }
        
        Logger.team('♻️ Reutilizando jugador temporal existente: ${tempPlayerRef.id}');
      } else {
        // Crear nuevo jugador temporal con userId original
        tempPlayerRef = await _firestore.collection('tempPlayers').add({
          'teamId': teamId,
          'nombre': firstName,
          'apellido': lastName,
          'originalUserId': userId,  // 🔑 CLAVE: Guardar userId original
          'createdAt': FieldValue.serverTimestamp(),
          'createdBy': 'admin_kick',
        });
        Logger.debug('Jugador temporal creado: ${tempPlayerRef.id}', 'TEAM');
      }

      // 3. Si tiene multas, transferirlas al jugador temporal
      if (finesSnapshot.docs.isNotEmpty) {
        Logger.debug('Transfiriendo ${finesSnapshot.docs.length} multas', 'TEAM');

        // Transferir todas las multas al jugador temporal
        final batch = _firestore.batch();
        for (var doc in finesSnapshot.docs) {
          batch.update(doc.reference, {
            'tempPlayerId': tempPlayerRef.id,
            'jugadorName': userName, // Mantener el nombre para mostrar
            'jugadorId': FieldValue.delete(),
          });
        }
        await batch.commit();

        Logger.team('${finesSnapshot.docs.length} multas transferidas exitosamente');
      } else {
        Logger.team('Jugador sin multas');
      }

      // 3b. Si tiene pagos, transferirlos al jugador temporal
      if (paymentsSnapshot.docs.isNotEmpty) {
        Logger.debug('Transfiriendo ${paymentsSnapshot.docs.length} pagos', 'TEAM');

        final batch = _firestore.batch();
        for (var doc in paymentsSnapshot.docs) {
          batch.update(doc.reference, {
            'tempPlayerId': tempPlayerRef.id,
            'jugadorName': userName,
            'jugadorId': FieldValue.delete(),
          });
        }
        await batch.commit();

        Logger.team('${paymentsSnapshot.docs.length} pagos transferidos exitosamente');
      } else {
        Logger.team('Jugador sin pagos');
      }

      if (finesSnapshot.docs.isEmpty && paymentsSnapshot.docs.isEmpty) {
        Logger.team('Jugador temporal creado para historial (sin multas ni pagos)');
      }

      // 4. Eliminar al usuario del equipo
      await _firestore.collection('teamMembers').doc('${teamId}_$userId').delete();

      // Registrar acción en auditoría
      final kickedBy = await _getCurrentUserInfo();
      if (kickedBy != null) {
        await _auditService.logAction(
          teamId: teamId,
          userId: kickedBy['userId']!,
          userName: kickedBy['userName']!,
          actionType: 'delete',
          entityType: 'member',
          entityId: userId,
          entityName: userName,
          description: 'Expulsó a $userName del equipo',
        );
      }

      Logger.team('Jugador expulsado del equipo exitosamente');
    } catch (e) {
      Logger.error('Error expulsando jugador', error: e, tag: 'TEAM');
      rethrow;
    }
  }

  // Eliminar equipo completamente (privado)
  Future<void> _deleteTeamCompletely(String teamId) async {
    final batch = _firestore.batch();

    // Eliminar todos los miembros del equipo
    final teamMembers = await _firestore
        .collection('teamMembers')
        .where('teamId', isEqualTo: teamId)
        .get();
    for (var doc in teamMembers.docs) {
      batch.delete(doc.reference);
    }

    // Eliminar todas las sanciones
    final sanctions = await _firestore
        .collection('sanctions')
        .where('teamId', isEqualTo: teamId)
        .get();
    for (var doc in sanctions.docs) {
      batch.delete(doc.reference);
    }

    // Eliminar todos los jugadores temporales
    final tempPlayers = await _firestore
        .collection('tempPlayers')
        .where('teamId', isEqualTo: teamId)
        .get();
    for (var doc in tempPlayers.docs) {
      batch.delete(doc.reference);
    }

    // Eliminar todas las multas
    final fines = await _firestore
        .collection('fines')
        .where('teamId', isEqualTo: teamId)
        .get();
    for (var doc in fines.docs) {
      batch.delete(doc.reference);
    }

    // Eliminar todos los pagos
    final payments = await _firestore
        .collection('payments')
        .where('teamId', isEqualTo: teamId)
        .get();
    for (var doc in payments.docs) {
      batch.delete(doc.reference);
    }

    // Eliminar todos los gastos
    final expenses = await _firestore
        .collection('expenses')
        .where('teamId', isEqualTo: teamId)
        .get();
    for (var doc in expenses.docs) {
      batch.delete(doc.reference);
    }

    // Ejecutar todas las eliminaciones
    await batch.commit();

    // Eliminar el equipo
    await _firestore.collection('teams').doc(teamId).delete();

    Logger.team('Equipo eliminado: ${teamMembers.docs.length} miembros, ${sanctions.docs.length} sanciones, ${tempPlayers.docs.length} jugadores temp, ${fines.docs.length} multas, ${payments.docs.length} pagos, ${expenses.docs.length} gastos');
  }

  // ==================== TEMP PLAYERS ====================

  // Crear jugador temporal
  Future<String> createTempPlayer({
    required String teamId,
    required String nombre,
    required String apellido,
  }) async {
    try {
      Logger.team('Creando jugador temporal');
      Logger.debug('teamId: $teamId, nombre: $nombre, apellido: $apellido', 'TEAM');
      
      DocumentReference ref = await _firestore.collection('tempPlayers').add({
        'teamId': teamId,
        'nombre': nombre,
        'apellido': apellido,
        'createdAt': FieldValue.serverTimestamp(),
      });
      
      Logger.team('Jugador temporal creado, ID: ${ref.id}');
      
      return ref.id;
    } catch (e) {
      Logger.error('Error creando jugador temporal', error: e, tag: 'TEAM');
      rethrow;
    }
  }

  // Obtener jugadores temporales
  Stream<List<TempPlayer>> getTempPlayers(String teamId) {
    return _firestore
        .collection('tempPlayers')
        .where('teamId', isEqualTo: teamId)
        .snapshots()
        .map((snapshot) =>
            snapshot.docs.map((doc) => TempPlayer.fromFirestore(doc)).toList());
  }

  // Reasignar multas de jugador temporal cuando el jugador real vuelve
  Future<void> _reassignFinesFromTempPlayer({
    required String teamId,
    required String userId,
    required String userName,
  }) async {
    try {
      Logger.team('Buscando jugador temporal para reasignar multas');
      
      // Buscar jugador temporal con el mismo nombre en el equipo
      final tempPlayerQuery = await _firestore
          .collection('tempPlayers')
          .where('teamId', isEqualTo: teamId)
          .get();

      TempPlayer? matchingTempPlayer;
      String? tempPlayerId;

      // Buscar coincidencia por nombre (comparar nombre completo o partes)
      for (var doc in tempPlayerQuery.docs) {
        final tempPlayer = TempPlayer.fromFirestore(doc);
        final tempFullName = '${tempPlayer.nombre} ${tempPlayer.apellido}'.trim();
        
        // Comparar ignorando mayúsculas/minúsculas
        if (tempFullName.toLowerCase() == userName.toLowerCase()) {
          matchingTempPlayer = tempPlayer;
          tempPlayerId = doc.id;
          break;
        }
      }

      if (matchingTempPlayer == null || tempPlayerId == null) {
        Logger.debug('No se encontró jugador temporal con nombre: $userName', 'TEAM');
        return;
      }

      Logger.team('Jugador temporal encontrado: $tempPlayerId');

      // Obtener todas las multas del jugador temporal
      final finesQuery = await _firestore
          .collection('fines')
          .where('teamId', isEqualTo: teamId)
          .where('tempPlayerId', isEqualTo: tempPlayerId)
          .get();

      if (finesQuery.docs.isEmpty) {
        Logger.debug('El jugador temporal no tiene multas', 'TEAM');
        // Eliminar jugador temporal vacío
        await _firestore.collection('tempPlayers').doc(tempPlayerId).delete();
        return;
      }

      Logger.team('Reasignando ${finesQuery.docs.length} multas al jugador real');

      // Reasignar todas las multas al jugador real
      final batch = _firestore.batch();
      for (var doc in finesQuery.docs) {
        batch.update(doc.reference, {
          'jugadorId': userId,
          'jugadorName': userName,
          'tempPlayerId': FieldValue.delete(),
        });
      }
      await batch.commit();

      // Eliminar el jugador temporal
      await _firestore.collection('tempPlayers').doc(tempPlayerId).delete();

      Logger.team('✅ ${finesQuery.docs.length} multas reasignadas y jugador temporal eliminado');
    } catch (e) {
      Logger.error('Error reasignando multas de jugador temporal', error: e, tag: 'TEAM');
      // No lanzar error, es opcional
    }
  }

  // Eliminar jugador temporal
  Future<void> deleteTempPlayer(String tempPlayerId) async {
    try {
      await _firestore.collection('tempPlayers').doc(tempPlayerId).delete();
    } catch (e) {
      rethrow;
    }
  }

  // Vincular jugador temporal con usuario registrado
  Future<void> linkTempPlayerToUser({
    required String tempPlayerId,
    required String userId,
    required String userName,
  }) async {
    try {
      Logger.team('Vinculando jugador temporal con usuario');
      Logger.debug('tempPlayerId: $tempPlayerId, userId: $userId, userName: $userName', 'TEAM');

      // Primero obtener el jugador temporal para verificar que existe y obtener teamId
      final tempPlayerDoc = await _firestore.collection('tempPlayers').doc(tempPlayerId).get();
      
      if (!tempPlayerDoc.exists) {
        throw Exception('Jugador temporal no encontrado');
      }
      
      final tempPlayerData = tempPlayerDoc.data()!;
      final teamId = tempPlayerData['teamId'] as String;
      
      Logger.debug('Jugador temporal encontrado, equipo: $teamId', 'TEAM');

      // Obtener todas las multas del jugador temporal
      final finesSnapshot = await _firestore
          .collection('fines')
          .where('tempPlayerId', isEqualTo: tempPlayerId)
          .where('teamId', isEqualTo: teamId)
          .get();

      Logger.debug('Encontradas ${finesSnapshot.docs.length} multas para transferir', 'TEAM');

      // Obtener todos los pagos del jugador temporal
      final paymentsSnapshot = await _firestore
          .collection('payments')
          .where('tempPlayerId', isEqualTo: tempPlayerId)
          .where('teamId', isEqualTo: teamId)
          .get();

      Logger.debug('Encontrados ${paymentsSnapshot.docs.length} pagos para transferir', 'TEAM');

      // Transferir multas y pagos al usuario registrado
      final batch = _firestore.batch();
      
      for (var doc in finesSnapshot.docs) {
        batch.update(doc.reference, {
          'jugadorId': userId,
          'jugadorName': userName,
          'tempPlayerId': FieldValue.delete(),
        });
      }

      for (var doc in paymentsSnapshot.docs) {
        batch.update(doc.reference, {
          'jugadorId': userId,
          'jugadorName': userName,
          'tempPlayerId': FieldValue.delete(),
        });
      }

      // Ejecutar las actualizaciones
      await batch.commit();

      Logger.debug('Multas y pagos actualizados, eliminando jugador temporal', 'TEAM');

      // Eliminar el jugador temporal
      await _firestore.collection('tempPlayers').doc(tempPlayerId).delete();

      Logger.team('linkTempPlayerToUser exitoso: ${finesSnapshot.docs.length} multas y ${paymentsSnapshot.docs.length} pagos transferidos');
    } catch (e) {
      Logger.error('Error vinculando jugador temporal', error: e, tag: 'TEAM');
      rethrow;
    }
  }

  // ==================== FINES ====================

  // Crear multa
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
    String? creadoPorNombre,
  }) async {
    try {
      final fineData = {
        'teamId': teamId,
        'jugadorId': jugadorId,
        'tempPlayerId': tempPlayerId,
        'sancionId': sancionId,
        'monto': monto,
        'montoPagado': 0,
        'montoPendiente': monto,
        'estado': 'pendiente',
        'notas': notas,
        'createdAt': FieldValue.serverTimestamp(),
        'creadoPor': creadoPor,
        'jugadorName': jugadorName,
        'sancionName': sancionName,
        'cantidadMultiplicador': cantidadMultiplicador,
        'detalleCalculo': detalleCalculo,
      };

      DocumentReference ref = await _firestore.collection('fines').add(fineData);

      // Registrar acción en auditoría
      if (creadoPorNombre != null) {
        await _auditService.logAction(
          teamId: teamId,
          userId: creadoPor,
          userName: creadoPorNombre,
          actionType: 'create',
          entityType: 'fine',
          entityId: ref.id,
          entityName: jugadorName,
          dataAfter: {'monto': monto, 'sancionName': sancionName, 'jugadorName': jugadorName},
          description: AuditLogService.generateDescription(
            actionType: 'create',
            entityType: 'fine',
            entityName: jugadorName,
            dataAfter: {'monto': monto, 'sancionName': sancionName},
          ),
        );
      }

      // ✅ OPTIMIZACIÓN: Actualizar stats agregados automáticamente
      final fine = Fine(
        id: ref.id,
        teamId: teamId,
        jugadorId: jugadorId,
        tempPlayerId: tempPlayerId,
        sancionId: sancionId,
        monto: monto,
        montoPagado: 0,
        montoPendiente: monto,
        estado: 'pendiente',
        notas: notas,
        createdAt: DateTime.now(),
        creadoPor: creadoPor,
        jugadorName: jugadorName,
        sancionName: sancionName,
        cantidadMultiplicador: cantidadMultiplicador,
        detalleCalculo: detalleCalculo,
      );
      await _statsService.updateStatsOnFineCreated(fine);
      Logger.firebase('Stats actualizados después de crear multa', 'STATS');

      return ref.id;
    } catch (e) {
      rethrow;
    }
  }

  // Eliminar multa (debe eliminar también sus pagos)
  Future<void> deleteFine(String fineId, {String? userId, String? userName}) async {
    try {
      Logger.debug('Eliminando multa $fineId', 'FIRESTORE');

      // Obtener datos de la multa antes de eliminarla (para auditoría)
      final fineDoc = await _firestore.collection('fines').doc(fineId).get();
      final fineData = fineDoc.data();

      // 1. Eliminar todos los pagos asociados a esta multa
      final paymentsSnapshot = await _firestore
          .collection('payments')
          .where('fineId', isEqualTo: fineId)
          .get();

      Logger.debug('Pagos asociados: ${paymentsSnapshot.docs.length}', 'FIRESTORE');

      // Eliminar pagos en batch
      if (paymentsSnapshot.docs.isNotEmpty) {
        final batch = _firestore.batch();
        for (var doc in paymentsSnapshot.docs) {
          batch.delete(doc.reference);
        }
        await batch.commit();

        Logger.debug('${paymentsSnapshot.docs.length} pagos eliminados', 'FIRESTORE');
      }

      // 2. Eliminar la multa
      await _firestore.collection('fines').doc(fineId).delete();

      // Registrar acción en auditoría
      if (userId != null && userName != null && fineData != null) {
        await _auditService.logAction(
          teamId: fineData['teamId'] ?? '',
          userId: userId,
          userName: userName,
          actionType: 'delete',
          entityType: 'fine',
          entityId: fineId,
          entityName: fineData['jugadorName'],
          dataBefore: {'monto': fineData['monto'], 'sancionName': fineData['sancionName']},
          description: AuditLogService.generateDescription(
            actionType: 'delete',
            entityType: 'fine',
            entityName: fineData['jugadorName'],
            dataBefore: {'monto': fineData['monto']},
          ),
        );
      }

      // ✅ OPTIMIZACIÓN: Recalcular stats después de eliminar
      if (fineData != null && fineData['teamId'] != null) {
        try {
          await _statsService.rebuildTeamStats(fineData['teamId']);
          Logger.firebase('Stats recalculados después de eliminar multa', 'STATS');
        } catch (e) {
          Logger.warning('Error recalculando stats (no crítico): $e', 'STATS');
        }
      }

      Logger.debug('Multa eliminada exitosamente', 'FIRESTORE');
    } catch (e) {
      Logger.error('Error eliminando multa', error: e, tag: 'FIRESTORE');
      rethrow;
    }
  }

  // Obtener multas del equipo
  Stream<List<Fine>> getTeamFines(String teamId, {String? estado}) {
    Query query = _firestore
        .collection('fines')
        .where('teamId', isEqualTo: teamId)
        .orderBy('createdAt', descending: true);

    if (estado != null) {
      query = query.where('estado', isEqualTo: estado);
    }

    return query.snapshots().map((snapshot) =>
        snapshot.docs.map((doc) => Fine.fromFirestore(doc)).toList());
  }

  // Obtener multas de un jugador
  Stream<List<Fine>> getPlayerFines(String teamId, String jugadorId) {
    return _firestore
        .collection('fines')
        .where('teamId', isEqualTo: teamId)
        .where('jugadorId', isEqualTo: jugadorId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) =>
            snapshot.docs.map((doc) => Fine.fromFirestore(doc)).toList());
  }

  // Obtener estadísticas del jugador
  Future<Map<String, double>> getPlayerStats(String teamId, String jugadorId) async {
    try {
      // Obtener todas las multas del jugador
      QuerySnapshot finesQuery = await _firestore
          .collection('fines')
          .where('teamId', isEqualTo: teamId)
          .where('jugadorId', isEqualTo: jugadorId)
          .get();

      double totalDeuda = 0;
      double totalPagado = 0;
      double totalPendiente = 0;

      for (var doc in finesQuery.docs) {
        Map<String, dynamic> data = doc.data() as Map<String, dynamic>;
        double monto = (data['monto'] ?? 0).toDouble();
        double montoPagado = (data['montoPagado'] ?? 0).toDouble();
        double montoPendiente = (data['montoPendiente'] ?? 0).toDouble();
        
        totalDeuda += monto;
        totalPagado += montoPagado;
        totalPendiente += montoPendiente;
      }

      Logger.debug('PlayerStats $jugadorId - Deuda: \$${totalDeuda.toStringAsFixed(2)}, Pagado: \$${totalPagado.toStringAsFixed(2)}, Pendiente: \$${totalPendiente.toStringAsFixed(2)}', 'FIRESTORE');

      return {
        'totalDeuda': totalDeuda,
        'totalPagado': totalPagado,
        'totalPendiente': totalPendiente,
      };
    } catch (e) {
      Logger.error('Error en getPlayerStats', error: e, tag: 'FIRESTORE');
      return {
        'totalDeuda': 0,
        'totalPagado': 0,
        'totalPendiente': 0,
      };
    }
  }

  // Obtener estadísticas del equipo
  Future<Map<String, double>> getTeamStats(String teamId) async {
    try {
      QuerySnapshot finesQuery = await _firestore
          .collection('fines')
          .where('teamId', isEqualTo: teamId)
          .get();

      double totalDeuda = 0;
      double totalPagado = 0;
      double totalPendiente = 0;

      for (var doc in finesQuery.docs) {
        Map<String, dynamic> data = doc.data() as Map<String, dynamic>;
        totalDeuda += (data['monto'] ?? 0).toDouble();
        totalPagado += (data['montoPagado'] ?? 0).toDouble();
        totalPendiente += (data['montoPendiente'] ?? 0).toDouble();
      }

      return {
        'totalDeuda': totalDeuda,
        'totalPagado': totalPagado,
        'totalPendiente': totalPendiente,
      };
    } catch (e) {
      return {
        'totalDeuda': 0,
        'totalPagado': 0,
        'totalPendiente': 0,
      };
    }
  }

  // ==================== PAYMENTS ====================

  // Registrar pago
  Future<void> registerPayment({
    required String fineId,
    required String teamId,
    required String jugadorId,
    required double montoPagado,
    required String registradoPor,
    required String jugadorName,
    String? registradoPorNombre,
  }) async {
    try {
      // Obtener la multa actual
      DocumentSnapshot fineDoc = await _firestore.collection('fines').doc(fineId).get();
      if (!fineDoc.exists) throw Exception('Multa no encontrada');

      Map<String, dynamic> fineData = fineDoc.data() as Map<String, dynamic>;
      double montoActualPagado = (fineData['montoPagado'] ?? 0).toDouble();
      double montoTotal = (fineData['monto'] ?? 0).toDouble();
      double nuevoMontoPagado = montoActualPagado + montoPagado;
      double nuevoMontoPendiente = montoTotal - nuevoMontoPagado;

      String nuevoEstado = 'pendiente';
      if (nuevoMontoPendiente <= 0) {
        nuevoEstado = 'pagada';
        nuevoMontoPendiente = 0;
      } else if (nuevoMontoPagado > 0) {
        nuevoEstado = 'parcial';
      }

      // Crear el registro de pago
      final paymentRef = await _firestore.collection('payments').add({
        'fineId': fineId,
        'teamId': teamId,
        'jugadorId': jugadorId,
        'montoPagado': montoPagado,
        'fechaPago': FieldValue.serverTimestamp(),
        'registradoPor': registradoPor,
        'jugadorName': jugadorName,
      });

      // Actualizar la multa
      await _firestore.collection('fines').doc(fineId).update({
        'montoPagado': nuevoMontoPagado,
        'montoPendiente': nuevoMontoPendiente,
        'estado': nuevoEstado,
      });

      // Registrar acción en auditoría
      if (registradoPorNombre != null) {
        await _auditService.logAction(
          teamId: teamId,
          userId: registradoPor,
          userName: registradoPorNombre,
          actionType: 'create',
          entityType: 'payment',
          entityId: paymentRef.id,
          entityName: jugadorName,
          dataAfter: {'montoPagado': montoPagado, 'jugadorName': jugadorName},
          description: AuditLogService.generateDescription(
            actionType: 'create',
            entityType: 'payment',
            entityName: jugadorName,
            dataAfter: {'montoPagado': montoPagado},
          ),
        );
      }

      // ✅ OPTIMIZACIÓN: Actualizar stats agregados automáticamente
      final payment = Payment(
        id: paymentRef.id,
        fineId: fineId,
        teamId: teamId,
        jugadorId: jugadorId,
        montoPagado: montoPagado,
        fechaPago: DateTime.now(),
        registradoPor: registradoPor,
        jugadorName: jugadorName,
      );
      await _statsService.updateStatsOnPaymentCreated(payment, teamId, jugadorId, jugadorName);
      Logger.firebase('Stats actualizados después de registrar pago', 'STATS');
    } catch (e) {
      rethrow;
    }
  }

  // Eliminar pago (revierte el pago)
  Future<void> deletePayment(String paymentId, {String? userId, String? userName}) async {
    try {
      Logger.debug('Eliminando pago $paymentId', 'TRANSACTION');

      // 1. Obtener el pago
      DocumentSnapshot paymentDoc = await _firestore.collection('payments').doc(paymentId).get();
      if (!paymentDoc.exists) {
        throw Exception('Pago no encontrado');
      }

      Map<String, dynamic> paymentData = paymentDoc.data() as Map<String, dynamic>;
      final teamId = paymentData['teamId'];
      final jugadorName = paymentData['jugadorName'];
      String fineId = paymentData['fineId'];
      double montoPagado = (paymentData['montoPagado'] ?? 0).toDouble();

      Logger.debug('fineId: $fineId, monto a revertir: \$$montoPagado', 'TRANSACTION');

      // 2. Obtener la multa actual
      DocumentSnapshot fineDoc = await _firestore.collection('fines').doc(fineId).get();
      if (!fineDoc.exists) {
        throw Exception('Multa asociada no encontrada');
      }

      Map<String, dynamic> fineData = fineDoc.data() as Map<String, dynamic>;
      double montoActualPagado = (fineData['montoPagado'] ?? 0).toDouble();
      double montoTotal = (fineData['monto'] ?? 0).toDouble();
      
      // 3. Calcular nuevos valores (revertir el pago)
      double nuevoMontoPagado = montoActualPagado - montoPagado;
      if (nuevoMontoPagado < 0) nuevoMontoPagado = 0;
      
      double nuevoMontoPendiente = montoTotal - nuevoMontoPagado;

      // 4. Determinar nuevo estado
      String nuevoEstado = 'pendiente';
      if (nuevoMontoPagado <= 0) {
        nuevoEstado = 'pendiente';
      } else if (nuevoMontoPagado >= montoTotal) {
        nuevoEstado = 'pagada';
      } else {
        nuevoEstado = 'parcial';
      }

      Logger.debug('Actualizado: montoPagado \$$montoActualPagado → \$$nuevoMontoPagado, pendiente: \$$nuevoMontoPendiente, estado: $nuevoEstado', 'TRANSACTION');

      // 5. Actualizar la multa
      await _firestore.collection('fines').doc(fineId).update({
        'montoPagado': nuevoMontoPagado,
        'montoPendiente': nuevoMontoPendiente,
        'estado': nuevoEstado,
      });

      // 6. Eliminar el pago
      await _firestore.collection('payments').doc(paymentId).delete();

      // Registrar acción en auditoría
      if (userId != null && userName != null) {
        await _auditService.logAction(
          teamId: teamId ?? '',
          userId: userId,
          userName: userName,
          actionType: 'delete',
          entityType: 'payment',
          entityId: paymentId,
          entityName: jugadorName,
          dataBefore: {'montoPagado': montoPagado},
          description: AuditLogService.generateDescription(
            actionType: 'delete',
            entityType: 'payment',
            entityName: jugadorName,
            dataBefore: {'montoPagado': montoPagado},
          ),
        );
      }

      // ✅ OPTIMIZACIÓN: Recalcular stats después de eliminar pago
      if (teamId != null) {
        try {
          await _statsService.rebuildTeamStats(teamId);
          Logger.firebase('Stats recalculados después de eliminar pago', 'STATS');
        } catch (e) {
          Logger.warning('Error recalculando stats (no crítico): $e', 'STATS');
        }
      }

      Logger.transaction('Pago eliminado y multa revertida exitosamente');
    } catch (e) {
      Logger.error('Error eliminando pago', error: e, tag: 'TRANSACTION');
      rethrow;
    }
  }

  // Obtener pagos del equipo
  Stream<List<Payment>> getTeamPayments(String teamId) {
    return _firestore
        .collection('payments')
        .where('teamId', isEqualTo: teamId)
        .orderBy('fechaPago', descending: true)
        .snapshots()
        .map((snapshot) =>
            snapshot.docs.map((doc) => Payment.fromFirestore(doc)).toList());
  }

  // Obtener pagos de una multa específica
  Stream<List<Payment>> getFinePayments(String fineId) {
    Logger.debug('getFinePayments iniciado para fineId: $fineId', 'TRANSACTION');
    
    return _firestore
        .collection('payments')
        .where('fineId', isEqualTo: fineId)
        .orderBy('fechaPago', descending: true)
        .snapshots()
        .map((snapshot) {
          Logger.debug('${snapshot.docs.length} pagos encontrados', 'TRANSACTION');
          return snapshot.docs.map((doc) => Payment.fromFirestore(doc)).toList();
        })
        .handleError((error) {
          Logger.error('Error obteniendo pagos de multa', error: error, tag: 'TRANSACTION');
        });
  }

  // ==================== DUPLICACIÓN DE MULTAS ====================

  /// Duplicar el monto de una multa (para jugadores morosos)
  Future<void> duplicateFine({
    required String fineId,
    required String userId,
    required String userName,
  }) async {
    try {
      Logger.debug('Duplicando multa $fineId por $userName', 'FINE');

      // Obtener la multa actual
      DocumentSnapshot fineDoc = await _firestore.collection('fines').doc(fineId).get();
      if (!fineDoc.exists) throw Exception('Multa no encontrada');

      Fine fine = Fine.fromFirestore(fineDoc);

      // Calcular nuevo monto (el doble del actual)
      double nuevoMonto = fine.monto * 2;
      double nuevoMontoPendiente = nuevoMonto - fine.montoPagado;

      // Crear entrada en historial
      Map<String, dynamic> nuevaEntradaHistorial = {
        'accion': 'duplicar',
        'montoAnterior': fine.monto,
        'montoNuevo': nuevoMonto,
        'fecha': DateTime.now().toIso8601String(),
        'realizadoPor': userId,
        'realizadoPorNombre': userName,
        'vecesDuplicada': fine.vecesDuplicada,
      };

      // Actualizar historial
      List<Map<String, dynamic>> nuevoHistorial = List.from(fine.historialDuplicaciones);
      nuevoHistorial.add(nuevaEntradaHistorial);

      // Actualizar multa
      await _firestore.collection('fines').doc(fineId).update({
        'monto': nuevoMonto,
        'montoPendiente': nuevoMontoPendiente,
        'vecesDuplicada': fine.vecesDuplicada + 1,
        'historialDuplicaciones': nuevoHistorial,
      });

      // Registrar acción en auditoría
      await _auditService.logAction(
        teamId: fine.teamId,
        userId: userId,
        userName: userName,
        actionType: 'update',
        entityType: 'fine',
        entityId: fineId,
        entityName: fine.jugadorName,
        dataBefore: {'monto': fine.monto},
        dataAfter: {'monto': nuevoMonto, 'accion': 'duplicar'},
        description: 'Duplicó la multa de ${fine.jugadorName}: ${fine.monto}€ → ${nuevoMonto}€',
      );

      Logger.firebase('Multa duplicada: ${fine.monto}€ → $nuevoMonto€', 'FINE');
    } catch (e) {
      Logger.error('Error duplicando multa', error: e, tag: 'FINE');
      rethrow;
    }
  }

  /// Deshacer última duplicación (volver al monto anterior)
  Future<void> undoDuplicateFine({
    required String fineId,
    required String userId,
    required String userName,
  }) async {
    try {
      Logger.debug('Deshaciendo duplicación de multa $fineId', 'FINE');

      // Obtener la multa actual
      DocumentSnapshot fineDoc = await _firestore.collection('fines').doc(fineId).get();
      if (!fineDoc.exists) throw Exception('Multa no encontrada');

      Fine fine = Fine.fromFirestore(fineDoc);

      // Verificar que haya duplicaciones que deshacer
      if (fine.vecesDuplicada == 0) {
        throw Exception('No hay duplicaciones para deshacer');
      }

      // Buscar la última duplicación en el historial (ignorando deshaceres)
      // IMPORTANTE: Contar duplicaciones activas vs deshaceres
      int duplicacionesActivas = 0;
      Map<String, dynamic>? ultimaDuplicacionActiva;
      
      for (int i = fine.historialDuplicaciones.length - 1; i >= 0; i--) {
        final entry = fine.historialDuplicaciones[i];
        if (entry['accion'] == 'duplicar') {
          duplicacionesActivas++;
        } else if (entry['accion'] == 'deshacer') {
          duplicacionesActivas--;
        }
        
        // Si encontramos una duplicación y aún hay duplicaciones activas, esa es la última activa
        if (entry['accion'] == 'duplicar' && ultimaDuplicacionActiva == null && duplicacionesActivas > 0) {
          ultimaDuplicacionActiva = entry;
          break;
        }
      }
      
      if (ultimaDuplicacionActiva == null) {
        throw Exception('No se encontró ninguna duplicación activa en el historial');
      }
      
      double montoAnterior = (ultimaDuplicacionActiva['montoAnterior'] ?? fine.montoOriginal).toDouble();
      
      // Calcular nuevo monto pendiente
      double nuevoMontoPendiente = montoAnterior - fine.montoPagado;
      if (nuevoMontoPendiente < 0) nuevoMontoPendiente = 0;

      // Actualizar estado según el nuevo monto pendiente
      String nuevoEstado = 'pendiente';
      if (nuevoMontoPendiente <= 0) {
        nuevoEstado = 'pagada';
      } else if (fine.montoPagado > 0) {
        nuevoEstado = 'parcial';
      }

      // Crear entrada en historial
      Map<String, dynamic> nuevaEntradaHistorial = {
        'accion': 'deshacer',
        'montoAnterior': fine.monto,
        'montoNuevo': montoAnterior,
        'fecha': DateTime.now().toIso8601String(),
        'realizadoPor': userId,
        'realizadoPorNombre': userName,
        'vecesDuplicada': fine.vecesDuplicada - 1,
      };

      // Actualizar historial (agregar nueva entrada)
      List<Map<String, dynamic>> nuevoHistorial = List.from(fine.historialDuplicaciones);
      nuevoHistorial.add(nuevaEntradaHistorial);

      // Actualizar multa
      await _firestore.collection('fines').doc(fineId).update({
        'monto': montoAnterior,
        'montoPendiente': nuevoMontoPendiente,
        'estado': nuevoEstado,
        'vecesDuplicada': fine.vecesDuplicada - 1,
        'historialDuplicaciones': nuevoHistorial,
      });

      // Registrar acción en auditoría
      await _auditService.logAction(
        teamId: fine.teamId,
        userId: userId,
        userName: userName,
        actionType: 'update',
        entityType: 'fine',
        entityId: fineId,
        entityName: fine.jugadorName,
        dataBefore: {'monto': fine.monto},
        dataAfter: {'monto': montoAnterior, 'accion': 'deshacer duplicación'},
        description: 'Deshizo duplicación de multa de ${fine.jugadorName}: ${fine.monto}€ → ${montoAnterior}€',
      );

      Logger.firebase('Duplicación deshecha: ${fine.monto}€ → $montoAnterior€', 'FINE');
    } catch (e) {
      Logger.error('Error deshaciendo duplicación', error: e, tag: 'FINE');
      rethrow;
    }
  }

  // ==================== EXPORTACIÓN ====================

  // Obtener todas las multas para exportar
  Future<List<Fine>> getAllFinesForExport(String teamId) async {
    try {
      QuerySnapshot snapshot = await _firestore
          .collection('fines')
          .where('teamId', isEqualTo: teamId)
          .orderBy('createdAt', descending: true)
          .get();

      return snapshot.docs.map((doc) => Fine.fromFirestore(doc)).toList();
    } catch (e) {
      rethrow;
    }
  }

  // Obtener todos los pagos para exportar
  Future<List<Payment>> getAllPaymentsForExport(String teamId) async {
    try {
      QuerySnapshot snapshot = await _firestore
          .collection('payments')
          .where('teamId', isEqualTo: teamId)
          .orderBy('fechaPago', descending: true)
          .get();

      return snapshot.docs.map((doc) => Payment.fromFirestore(doc)).toList();
    } catch (e) {
      rethrow;
    }
  }

  // ==================== TEAM EXPENSES ====================

  // Crear gasto del equipo
  Future<String> createExpense({
    required String teamId,
    required double monto,
    required String concepto,
    String? descripcion,
    required String registradoPor,
    required String registradoPorNombre,
  }) async {
    try {
      final expenseData = {
        'teamId': teamId,
        'monto': monto,
        'concepto': concepto,
        'descripcion': descripcion,
        'fecha': FieldValue.serverTimestamp(),
        'registradoPor': registradoPor,
        'registradoPorNombre': registradoPorNombre,
      };

      DocumentReference ref = await _firestore.collection('expenses').add(expenseData);
      
      // Registrar acción en auditoría
      await _auditService.logAction(
        teamId: teamId,
        userId: registradoPor,
        userName: registradoPorNombre,
        actionType: 'create',
        entityType: 'expense',
        entityId: ref.id,
        entityName: concepto,
        dataAfter: {'monto': monto, 'concepto': concepto},
        description: AuditLogService.generateDescription(
          actionType: 'create',
          entityType: 'expense',
          dataAfter: {'monto': monto, 'concepto': concepto},
        ),
      );

      Logger.team('Gasto registrado: $concepto - €$monto');
      return ref.id;
    } catch (e) {
      Logger.error('Error creando gasto', error: e, tag: 'EXPENSE');
      rethrow;
    }
  }

  // Obtener gastos del equipo
  Stream<List<TeamExpense>> getTeamExpenses(String teamId) {
    return _firestore
        .collection('expenses')
        .where('teamId', isEqualTo: teamId)
        .orderBy('fecha', descending: true)
        .snapshots()
        .map((snapshot) =>
            snapshot.docs.map((doc) => TeamExpense.fromFirestore(doc)).toList());
  }

  // Actualizar gasto
  Future<void> updateExpense({
    required String expenseId,
    required String teamId,
    required double monto,
    required String concepto,
    String? descripcion,
    String? userId,
    String? userName,
  }) async {
    try {
      // Obtener datos anteriores para auditoría
      final expenseDoc = await _firestore.collection('expenses').doc(expenseId).get();
      final dataBefore = expenseDoc.data();

      await _firestore.collection('expenses').doc(expenseId).update({
        'monto': monto,
        'concepto': concepto,
        'descripcion': descripcion,
      });

      // Registrar acción en auditoría
      if (userId != null && userName != null && dataBefore != null) {
        await _auditService.logAction(
          teamId: teamId,
          userId: userId,
          userName: userName,
          actionType: 'update',
          entityType: 'expense',
          entityId: expenseId,
          entityName: concepto,
          dataBefore: {'monto': dataBefore['monto'], 'concepto': dataBefore['concepto']},
          dataAfter: {'monto': monto, 'concepto': concepto},
          description: AuditLogService.generateDescription(
            actionType: 'update',
            entityType: 'expense',
            entityName: concepto,
            dataBefore: {'monto': dataBefore['monto']},
            dataAfter: {'monto': monto},
          ),
        );
      }

      Logger.team('Gasto actualizado: $expenseId - $concepto');
    } catch (e) {
      Logger.error('Error actualizando gasto', error: e, tag: 'EXPENSE');
      rethrow;
    }
  }

  // Eliminar gasto
  Future<void> deleteExpense(String expenseId, {String? userId, String? userName, String? teamId}) async {
    try {
      // Obtener datos del gasto antes de eliminarlo
      final expenseDoc = await _firestore.collection('expenses').doc(expenseId).get();
      final expenseData = expenseDoc.data();

      await _firestore.collection('expenses').doc(expenseId).delete();

      // Registrar acción en auditoría
      if (userId != null && userName != null && expenseData != null) {
        await _auditService.logAction(
          teamId: teamId ?? expenseData['teamId'] ?? '',
          userId: userId,
          userName: userName,
          actionType: 'delete',
          entityType: 'expense',
          entityId: expenseId,
          entityName: expenseData['concepto'],
          dataBefore: {'monto': expenseData['monto'], 'concepto': expenseData['concepto']},
          description: AuditLogService.generateDescription(
            actionType: 'delete',
            entityType: 'expense',
            dataBefore: {'monto': expenseData['monto']},
          ),
        );
      }

      Logger.team('Gasto eliminado: $expenseId');
    } catch (e) {
      Logger.error('Error eliminando gasto', error: e, tag: 'EXPENSE');
      rethrow;
    }
  }

  // Obtener estadísticas financieras del equipo
  Future<Map<String, double>> getTeamFinancialStats(String teamId) async {
    try {
      // Total recaudado (suma de todos los pagos)
      final paymentsSnapshot = await _firestore
          .collection('payments')
          .where('teamId', isEqualTo: teamId)
          .get();

      double totalRecaudado = 0;
      for (var doc in paymentsSnapshot.docs) {
        totalRecaudado += (doc.data()['montoPagado'] ?? 0).toDouble();
      }

      // Total gastado (suma de todos los gastos)
      final expensesSnapshot = await _firestore
          .collection('expenses')
          .where('teamId', isEqualTo: teamId)
          .get();

      double totalGastado = 0;
      for (var doc in expensesSnapshot.docs) {
        totalGastado += (doc.data()['monto'] ?? 0).toDouble();
      }

      final disponible = totalRecaudado - totalGastado;

      Logger.debug('Finanzas - Recaudado: €$totalRecaudado, Gastado: €$totalGastado, Disponible: €$disponible', 'FINANCE');

      return {
        'recaudado': totalRecaudado,
        'gastado': totalGastado,
        'disponible': disponible,
      };
    } catch (e) {
      Logger.error('Error obteniendo estadísticas financieras', error: e, tag: 'FINANCE');
      rethrow;
    }
  }

  // ==================== HELPERS ====================

  String _generateInvitationCode() {
    const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    String code = '';
    for (int i = 0; i < 6; i++) {
      code += chars[_random.nextInt(chars.length)];
    }
    return code;
  }
}
