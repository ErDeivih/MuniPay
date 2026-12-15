import 'dart:io';
import 'dart:typed_data';
import 'package:excel/excel.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../models/models.dart';
import '../utils/logger.dart';
import 'repositorio.dart';

class BackupService {
  final MuniRepository _repo = repositorio;

  String _nombreMiembro(Map<String, String> nombres, String userId) {
    return nombres[userId] ?? '';
  }

  /// Genera un backup completo de toda la aplicación en un archivo Excel
  /// Incluye: Equipos, Jugadores, Multas, Pagos, Gastos
  Future<String> exportarBackupCompleto(String teamId) async {
    try {
      Logger.info('📊 Iniciando exportación de backup completo...', 'BACKUP');
      final team = await _repo.getTeamById(teamId);
      if (team == null) throw Exception('Equipo no encontrado');
      final members = await _repo.getTeamMembersOnce(teamId);
      final fines = await _repo.getAllFinesForExport(teamId);
      final payments = await _repo.getAllPaymentsForExport(teamId);
      final expenses = await _repo.getTeamExpensesOnce(teamId);
      final nombres = {for (final m in members) m.userId: m.userName};

      final excel = Excel.createExcel();
      excel.delete('Sheet1');

      _crearHojaInfo(excel, team, miembros: members, nombres: nombres);
      _exportarEquipo(excel, team, nombres);
      _exportarJugadores(excel, members);
      _exportarMultas(excel, fines, nombres);
      _exportarPagos(excel, payments, nombres);
      _exportarGastos(excel, expenses, nombres);

      final bytes = excel.encode()!;
      final fileName = 'MuniPay_Backup_${DateTime.now().toString().replaceAll(':', '-').split('.')[0]}.xlsx';

      if (kIsWeb) {
        return await _guardarEnWeb(bytes, fileName);
      } else {
        return await _guardarYCompartir(bytes, fileName);
      }
    } catch (e) {
      Logger.error('Error al exportar backup', error: e, tag: 'BACKUP');
      rethrow;
    }
  }

  void _crearHojaInfo(Excel excel, Team team, {required List<TeamMember> miembros, required Map<String, String> nombres}) {
    final sheet = excel['📋 Info Backup'];
    sheet.appendRow([TextCellValue('BACKUP COMPLETO - MUNIPAY')]);
    sheet.appendRow([TextCellValue('')]);
    final creadorNombre = _nombreMiembro(nombres, team.creadoPor);
    sheet.appendRow([TextCellValue('Equipo:'), TextCellValue(team.nombre)]);
    sheet.appendRow([TextCellValue('Fecha Backup:'), TextCellValue(DateTime.now().toString())]);
    sheet.appendRow([TextCellValue('Creado Por:'), TextCellValue(creadorNombre.isEmpty ? 'Desconocido' : creadorNombre)]);
    sheet.appendRow([TextCellValue('ID Equipo:'), TextCellValue(team.id)]);
    sheet.appendRow([TextCellValue('ID Creador:'), TextCellValue(team.creadoPor)]);
    sheet.appendRow([TextCellValue('')]);
    sheet.appendRow([TextCellValue('⚠️ IMPORTANTE:')]);
    sheet.appendRow([TextCellValue('Este archivo contiene TODOS los datos del equipo.')]);
    sheet.appendRow([TextCellValue('Guárdalo en un lugar seguro como copia de seguridad.')]);
    Logger.info('✅ Hoja de información creada', 'BACKUP');
  }

  void _exportarEquipo(Excel excel, Team team, Map<String, String> nombres) {
    final sheet = excel['🏆 Equipo'];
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
    sheet.appendRow([
      TextCellValue(team.id),
      TextCellValue(team.nombre),
      TextCellValue(team.creadoPor),
      TextCellValue(_nombreMiembro(nombres, team.creadoPor)),
      TextCellValue(team.invitationCode ?? ''),
      TextCellValue(team.invitationActive.toString()),
      TextCellValue(team.acceptingMembers.toString()),
      TextCellValue(team.createdAt.toString()),
    ]);
    Logger.info('✅ Equipo exportado', 'BACKUP');
  }

  void _exportarJugadores(Excel excel, List<TeamMember> members) {
    final sheet = excel['👥 Jugadores'];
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
    for (final member in members) {
      sheet.appendRow([
        TextCellValue(member.id),
        TextCellValue(member.teamId),
        TextCellValue(member.userId),
        TextCellValue(member.userName),
        TextCellValue(member.userEmail),
        TextCellValue(member.rol),
        TextCellValue(member.estado),
        TextCellValue(member.joinedAt.toString()),
      ]);
    }
    Logger.info('✅ ${members.length} jugadores exportados', 'BACKUP');
  }

  void _exportarMultas(Excel excel, List<Fine> fines, Map<String, String> nombres) {
    final sheet = excel['💰 Multas'];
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
    for (final fine in fines) {
      sheet.appendRow([
        TextCellValue(fine.id),
        TextCellValue(fine.teamId),
        TextCellValue(fine.jugadorId ?? ''),
        TextCellValue(fine.tempPlayerId ?? ''),
        TextCellValue(fine.sancionId ?? ''),
        TextCellValue(fine.jugadorName),
        TextCellValue(fine.sancionName),
        TextCellValue(fine.monto.toString()),
        TextCellValue(fine.montoPagado.toString()),
        TextCellValue(fine.montoPendiente.toString()),
        TextCellValue(fine.estado),
        TextCellValue(fine.cantidadMultiplicador?.toString() ?? ''),
        TextCellValue(fine.detalleCalculo ?? ''),
        TextCellValue(fine.notas ?? ''),
        TextCellValue(fine.creadoPor),
        TextCellValue(_nombreMiembro(nombres, fine.creadoPor)),
        TextCellValue(fine.createdAt.toString()),
      ]);
    }
    Logger.info('✅ ${fines.length} multas exportadas', 'BACKUP');
  }

  void _exportarPagos(Excel excel, List<Payment> payments, Map<String, String> nombres) {
    final sheet = excel['💳 Pagos'];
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
    for (final payment in payments) {
      sheet.appendRow([
        TextCellValue(payment.id),
        TextCellValue(payment.fineId),
        TextCellValue(payment.teamId),
        TextCellValue(payment.jugadorId),
        TextCellValue(payment.jugadorName),
        TextCellValue(payment.montoPagado.toString()),
        TextCellValue(payment.registradoPor),
        TextCellValue(_nombreMiembro(nombres, payment.registradoPor)),
        TextCellValue(payment.notas ?? ''),
        TextCellValue(payment.fechaPago.toString()),
      ]);
    }
    Logger.info('✅ ${payments.length} pagos exportados', 'BACKUP');
  }

  void _exportarGastos(Excel excel, List<TeamExpense> expenses, Map<String, String> nombres) {
    final sheet = excel['📤 Gastos'];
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
    for (final expense in expenses) {
      String registradoPorNombre = expense.registradoPorNombre;
      if (registradoPorNombre.isEmpty) {
        registradoPorNombre = _nombreMiembro(nombres, expense.registradoPor);
      }
      sheet.appendRow([
        TextCellValue(expense.id),
        TextCellValue(expense.teamId),
        TextCellValue(expense.concepto),
        TextCellValue(expense.descripcion ?? ''),
        TextCellValue(expense.monto.toString()),
        TextCellValue(expense.registradoPor),
        TextCellValue(registradoPorNombre),
        TextCellValue(expense.fecha.toString()),
      ]);
    }
    Logger.info('✅ ${expenses.length} gastos exportados', 'BACKUP');
  }

  Future<String> _guardarEnWeb(List<int> bytes, String fileName) async {
    try {
      final xFile = XFile.fromData(
        Uint8List.fromList(bytes),
        name: fileName,
        mimeType: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      );
      await Share.shareXFiles([xFile], text: 'Backup completo MuniPay');
      Logger.info('✅ Backup exportado en web: $fileName', 'BACKUP');
      return fileName;
    } catch (e) {
      Logger.error('Error al guardar en web', error: e, tag: 'BACKUP');
      rethrow;
    }
  }

  Future<String> _guardarYCompartir(List<int> bytes, String fileName) async {
    try {
      final directory = await getApplicationDocumentsDirectory();
      final filePath = '${directory.path}/$fileName';
      final file = File(filePath);
      await file.writeAsBytes(bytes);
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
