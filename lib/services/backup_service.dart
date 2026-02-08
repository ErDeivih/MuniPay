import 'dart:io';
import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:excel/excel.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:cross_file/cross_file.dart';
import '../utils/logger.dart';

class BackupService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Genera un backup completo de toda la aplicación en un archivo Excel
  /// Incluye: Equipos, Jugadores, Multas, Pagos, Gastos
  Future<String> exportarBackupCompleto(String teamId) async {
    try {
      Logger.info('📊 Iniciando exportación de backup completo...', 'BACKUP');
      
      // Crear libro Excel
      final excel = Excel.createExcel();
      
      // Eliminar hoja por defecto
      excel.delete('Sheet1');
      
      // Información del backup
      await _crearHojaInfo(excel, teamId);
      
      // Exportar cada colección
      await _exportarEquipo(excel, teamId);
      await _exportarJugadores(excel, teamId);
      await _exportarMultas(excel, teamId);
      await _exportarPagos(excel, teamId);
      await _exportarGastos(excel, teamId);
      
      // Guardar archivo
      final bytes = excel.encode()!;
      final fileName = 'MuniPay_Backup_${DateTime.now().toString().replaceAll(':', '-').split('.')[0]}.xlsx';
      
      if (kIsWeb) {
        // En web, descargar directamente
        return await _guardarEnWeb(bytes, fileName);
      } else {
        // En móvil, guardar y compartir
        return await _guardarYCompartir(bytes, fileName);
      }
    } catch (e) {
      Logger.error('Error al exportar backup', error: e, tag: 'BACKUP');
      rethrow;
    }
  }

  /// Hoja de información general del backup
  Future<void> _crearHojaInfo(Excel excel, String teamId) async {
    final sheet = excel['📋 Info Backup'];
    
    // Obtener datos del equipo
    final teamDoc = await _firestore.collection('teams').doc(teamId).get();
    final teamData = teamDoc.data() ?? {};
    
    // Encabezados
    sheet.appendRow([
      TextCellValue('BACKUP COMPLETO - MUNIPAY'),
    ]);
    sheet.appendRow([TextCellValue('')]);
    
    // Obtener nombre del creador
    String creadorNombre = 'Desconocido';
    if (teamData['creadoPor'] != null) {
      final userDoc = await _firestore.collection('users').doc(teamData['creadoPor']).get();
      if (userDoc.exists) {
        final userData = userDoc.data();
        creadorNombre = userData?['displayName'] ?? userData?['email'] ?? 'Desconocido';
      }
    }
    
    sheet.appendRow([
      TextCellValue('Equipo:'),
      TextCellValue(teamData['name'] ?? 'Sin nombre'),
    ]);
    
    sheet.appendRow([
      TextCellValue('Fecha Backup:'),
      TextCellValue(DateTime.now().toString()),
    ]);
    
    sheet.appendRow([
      TextCellValue('Creado Por:'),
      TextCellValue(creadorNombre),
    ]);
    
    sheet.appendRow([
      TextCellValue('ID Equipo:'),
      TextCellValue(teamId),
    ]);
    
    sheet.appendRow([
      TextCellValue('ID Creador:'),
      TextCellValue(teamData['creadoPor']?.toString() ?? ''),
    ]);
    
    sheet.appendRow([TextCellValue('')]);
    sheet.appendRow([
      TextCellValue('⚠️ IMPORTANTE:'),
    ]);
    sheet.appendRow([
      TextCellValue('Este archivo contiene TODOS los datos del equipo.'),
    ]);
    sheet.appendRow([
      TextCellValue('Guárdalo en un lugar seguro como copia de seguridad.'),
    ]);
    
    Logger.info('✅ Hoja de información creada', 'BACKUP');
  }

  /// Exportar datos del equipo
  Future<void> _exportarEquipo(Excel excel, String teamId) async {
    final sheet = excel['🏆 Equipo'];
    
    // Encabezados
    sheet.appendRow([
      TextCellValue('ID'),
      TextCellValue('Nombre'),
      TextCellValue('Creado Por ID'),
      TextCellValue('Creado Por Nombre'),
      TextCellValue('Código Invitación'),
      TextCellValue('Invitación Activa'),
      TextCellValue('Aceptando Miembros'),
      TextCellValue('Fecha Creación'),
    ]);
    
    final doc = await _firestore.collection('teams').doc(teamId).get();
    if (doc.exists) {
      final data = doc.data()!;
      
      // Obtener nombre del creador
      String creadorNombre = '';
      if (data['creadoPor'] != null) {
        final userDoc = await _firestore.collection('users').doc(data['creadoPor']).get();
        if (userDoc.exists) {
          final userData = userDoc.data();
          creadorNombre = userData?['displayName'] ?? userData?['email'] ?? '';
        }
      }
      
      sheet.appendRow([
        TextCellValue(doc.id),
        TextCellValue(data['name']?.toString() ?? ''),
        TextCellValue(data['creadoPor']?.toString() ?? ''),
        TextCellValue(creadorNombre),
        TextCellValue(data['invitationCode']?.toString() ?? ''),
        TextCellValue(data['invitationActive']?.toString() ?? 'true'),
        TextCellValue(data['acceptingMembers']?.toString() ?? 'true'),
        TextCellValue(data['createdAt']?.toDate().toString() ?? ''),
      ]);
    }
    
    Logger.info('✅ Equipo exportado', 'BACKUP');
  }

  /// Exportar jugadores
  Future<void> _exportarJugadores(Excel excel, String teamId) async {
    final sheet = excel['👥 Jugadores'];
    
    // Encabezados
    sheet.appendRow([
      TextCellValue('ID'),
      TextCellValue('Team ID'),
      TextCellValue('User ID'),
      TextCellValue('Nombre'),
      TextCellValue('Email'),
      TextCellValue('Rol'),
      TextCellValue('Estado'),
      TextCellValue('Fecha Ingreso'),
    ]);
    
    final snapshot = await _firestore
        .collection('teamMembers')
        .where('teamId', isEqualTo: teamId)
        .get();
    
    for (var doc in snapshot.docs) {
      final data = doc.data();
      sheet.appendRow([
        TextCellValue(doc.id),
        TextCellValue(data['teamId']?.toString() ?? ''),
        TextCellValue(data['userId']?.toString() ?? ''),
        TextCellValue(data['userName']?.toString() ?? ''),
        TextCellValue(data['userEmail']?.toString() ?? ''),
        TextCellValue(data['rol']?.toString() ?? ''),
        TextCellValue(data['estado']?.toString() ?? ''),
        TextCellValue(data['joinedAt']?.toDate().toString() ?? ''),
      ]);
    }
    
    Logger.info('✅ ${snapshot.docs.length} jugadores exportados', 'BACKUP');
  }

  /// Exportar multas
  Future<void> _exportarMultas(Excel excel, String teamId) async {
    final sheet = excel['💰 Multas'];
    
    // Encabezados
    sheet.appendRow([
      TextCellValue('ID'),
      TextCellValue('Team ID'),
      TextCellValue('Jugador ID'),
      TextCellValue('Temp Player ID'),
      TextCellValue('Sanción ID'),
      TextCellValue('Jugador Nombre'),
      TextCellValue('Sanción Nombre'),
      TextCellValue('Monto'),
      TextCellValue('Monto Pagado'),
      TextCellValue('Monto Pendiente'),
      TextCellValue('Estado'),
      TextCellValue('Cantidad Multiplicador'),
      TextCellValue('Detalle Cálculo'),
      TextCellValue('Notas'),
      TextCellValue('Creado Por ID'),
      TextCellValue('Creado Por Nombre'),
      TextCellValue('Fecha'),
    ]);
    
    final snapshot = await _firestore
        .collection('fines')
        .where('teamId', isEqualTo: teamId)
        .get();
    
    for (var doc in snapshot.docs) {
      final data = doc.data();
      
      // Obtener nombre de quien creó la multa
      String creadoPorNombre = '';
      if (data['creadoPor'] != null) {
        final userDoc = await _firestore.collection('users').doc(data['creadoPor']).get();
        if (userDoc.exists) {
          final userData = userDoc.data();
          creadoPorNombre = userData?['displayName'] ?? userData?['email'] ?? '';
        }
      }
      
      sheet.appendRow([
        TextCellValue(doc.id),
        TextCellValue(data['teamId']?.toString() ?? ''),
        TextCellValue(data['jugadorId']?.toString() ?? ''),
        TextCellValue(data['tempPlayerId']?.toString() ?? ''),
        TextCellValue(data['sancionId']?.toString() ?? ''),
        TextCellValue(data['jugadorName']?.toString() ?? ''),
        TextCellValue(data['sancionName']?.toString() ?? ''),
        TextCellValue(data['monto']?.toString() ?? '0'),
        TextCellValue(data['montoPagado']?.toString() ?? '0'),
        TextCellValue(data['montoPendiente']?.toString() ?? '0'),
        TextCellValue(data['estado']?.toString() ?? ''),
        TextCellValue(data['cantidadMultiplicador']?.toString() ?? ''),
        TextCellValue(data['detalleCalculo']?.toString() ?? ''),
        TextCellValue(data['notas']?.toString() ?? ''),
        TextCellValue(data['creadoPor']?.toString() ?? ''),
        TextCellValue(creadoPorNombre),
        TextCellValue(data['createdAt']?.toDate().toString() ?? ''),
      ]);
    }
    
    Logger.info('✅ ${snapshot.docs.length} multas exportadas', 'BACKUP');
  }

  /// Exportar pagos
  Future<void> _exportarPagos(Excel excel, String teamId) async {
    final sheet = excel['💳 Pagos'];
    
    // Encabezados
    sheet.appendRow([
      TextCellValue('ID'),
      TextCellValue('Fine ID'),
      TextCellValue('Team ID'),
      TextCellValue('Jugador ID'),
      TextCellValue('Jugador Nombre'),
      TextCellValue('Monto Pagado'),
      TextCellValue('Registrado Por ID'),
      TextCellValue('Registrado Por Nombre'),
      TextCellValue('Notas'),
      TextCellValue('Fecha Pago'),
    ]);
    
    final snapshot = await _firestore
        .collection('payments')
        .where('teamId', isEqualTo: teamId)
        .get();
    
    for (var doc in snapshot.docs) {
      final data = doc.data();
      
      // Obtener nombre de quien registró
      String registradoPorNombre = '';
      if (data['registradoPor'] != null) {
        final userDoc = await _firestore.collection('users').doc(data['registradoPor']).get();
        if (userDoc.exists) {
          final userData = userDoc.data();
          registradoPorNombre = userData?['displayName'] ?? userData?['email'] ?? '';
        }
      }
      
      sheet.appendRow([
        TextCellValue(doc.id),
        TextCellValue(data['fineId']?.toString() ?? ''),
        TextCellValue(data['teamId']?.toString() ?? ''),
        TextCellValue(data['jugadorId']?.toString() ?? ''),
        TextCellValue(data['jugadorName']?.toString() ?? ''),
        TextCellValue(data['montoPagado']?.toString() ?? '0'),
        TextCellValue(data['registradoPor']?.toString() ?? ''),
        TextCellValue(registradoPorNombre),
        TextCellValue(data['notas']?.toString() ?? ''),
        TextCellValue(data['fechaPago']?.toDate().toString() ?? ''),
      ]);
    }
    
    Logger.info('✅ ${snapshot.docs.length} pagos exportados', 'BACKUP');
  }

  /// Exportar gastos
  Future<void> _exportarGastos(Excel excel, String teamId) async {
    final sheet = excel['📤 Gastos'];
    
    // Encabezados
    sheet.appendRow([
      TextCellValue('ID'),
      TextCellValue('Team ID'),
      TextCellValue('Concepto'),
      TextCellValue('Descripción'),
      TextCellValue('Monto'),
      TextCellValue('Registrado Por ID'),
      TextCellValue('Registrado Por Nombre'),
      TextCellValue('Fecha'),
    ]);
    
    final snapshot = await _firestore
        .collection('expenses')
        .where('teamId', isEqualTo: teamId)
        .get();
    
    for (var doc in snapshot.docs) {
      final data = doc.data();
      
      // Obtener nombre de quien registró
      String registradoPorNombre = data['registradoPorNombre']?.toString() ?? '';
      if (registradoPorNombre.isEmpty && data['registradoPor'] != null) {
        final userDoc = await _firestore.collection('users').doc(data['registradoPor']).get();
        if (userDoc.exists) {
          final userData = userDoc.data();
          registradoPorNombre = userData?['displayName'] ?? userData?['email'] ?? '';
        }
      }
      
      sheet.appendRow([
        TextCellValue(doc.id),
        TextCellValue(data['teamId']?.toString() ?? ''),
        TextCellValue(data['concepto']?.toString() ?? ''),
        TextCellValue(data['descripcion']?.toString() ?? ''),
        TextCellValue(data['monto']?.toString() ?? '0'),
        TextCellValue(data['registradoPor']?.toString() ?? ''),
        TextCellValue(registradoPorNombre),
        TextCellValue(data['fecha']?.toDate().toString() ?? ''),
      ]);
    }
    
    Logger.info('✅ ${snapshot.docs.length} gastos exportados', 'BACKUP');
  }

  /// Guardar archivo en web (descarga directa)
  Future<String> _guardarEnWeb(List<int> bytes, String fileName) async {
    try {
      // En web, usar download API del navegador
      final blob = bytes;
      
      // Crear un XFile temporal para compartir
      final xFile = XFile.fromData(
        Uint8List.fromList(blob),
        name: fileName,
        mimeType: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      );
      
      // Compartir (en web se descarga)
      await Share.shareXFiles([xFile], text: 'Backup completo MuniPay');
      
      Logger.info('✅ Backup exportado en web: $fileName', 'BACKUP');
      return fileName;
    } catch (e) {
      Logger.error('Error al guardar en web', error: e, tag: 'BACKUP');
      rethrow;
    }
  }

  /// Guardar y compartir archivo en móvil
  Future<String> _guardarYCompartir(List<int> bytes, String fileName) async {
    try {
      // Obtener directorio de documentos
      final directory = await getApplicationDocumentsDirectory();
      final filePath = '${directory.path}/$fileName';
      
      // Guardar archivo
      final file = File(filePath);
      await file.writeAsBytes(bytes);
      
      Logger.info('✅ Archivo guardado en: $filePath', 'BACKUP');
      
      // Compartir archivo
      await Share.shareXFiles(
        [XFile(filePath)],
        text: 'Backup completo MuniPay - ${DateTime.now().toString().split(' ')[0]}',
      );
      
      return filePath;
    } catch (e) {
      Logger.error('Error al guardar en móvil', error: e, tag: 'BACKUP');
      rethrow;
    }
  }
}
