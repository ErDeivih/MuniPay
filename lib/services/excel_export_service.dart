import 'dart:io';
import 'package:excel/excel.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:intl/intl.dart';
import '../models/models.dart';

class ExcelExportService {
  /// Exporta resumen completo del equipo a Excel con tablas formateadas y gráficas
  static Future<void> exportSummaryToExcel({
    required Team team,
    required List<Fine> fines,
    required List<Payment> payments,
    required List<Sanction> sanctions,
    required List<TeamMember> members,
    required List<TempPlayer> tempPlayers,
  }) async {
    try {
      // Crear libro Excel
      final excel = Excel.createExcel();
      
      // Eliminar hoja por defecto
      excel.delete('Sheet1');
      
      // Crear hojas
      _createResumenSheet(excel, team, fines, payments, members, tempPlayers);
      _createEstadisticasSheet(excel, fines, payments, members, tempPlayers);
      _createMultasSheet(excel, fines, sanctions, members, tempPlayers);
      _createPagosSheet(excel, payments, members, tempPlayers);
      
      // Guardar archivo
      final timestamp = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
      final fileName = 'Resumen_${_removeAccents(team.nombre)}_$timestamp.xlsx';
      
      // Obtener directorio de descargas
      Directory? directory;
      if (Platform.isAndroid) {
        directory = Directory('/storage/emulated/0/Download');
        if (!await directory.exists()) {
          directory = await getExternalStorageDirectory();
        }
      } else if (Platform.isIOS) {
        directory = await getApplicationDocumentsDirectory();
      } else if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
        directory = await getDownloadsDirectory();
      }
      
      if (directory == null) {
        throw Exception('No se pudo obtener el directorio de descargas');
      }
      
      final filePath = '${directory.path}/$fileName';
      final fileBytes = excel.encode();
      
      if (fileBytes != null) {
        File(filePath)
          ..createSync(recursive: true)
          ..writeAsBytesSync(fileBytes);
        
        // Compartir archivo
        await Share.shareXFiles(
          [XFile(filePath)],
          subject: 'Resumen de ${team.nombre}',
        );
      }
    } catch (e) {
      rethrow;
    }
  }
  
  /// Crear hoja de resumen general
  static void _createResumenSheet(
    Excel excel,
    Team team,
    List<Fine> fines,
    List<Payment> payments,
    List<TeamMember> members,
    List<TempPlayer> tempPlayers,
  ) {
    final sheet = excel['Resumen General'];
    
    // Título
    sheet.merge(CellIndex.indexByString('A1'), CellIndex.indexByString('D1'));
    var titleCell = sheet.cell(CellIndex.indexByString('A1'));
    titleCell.value = TextCellValue('RESUMEN GENERAL - ${_removeAccents(team.nombre).toUpperCase()}');
    titleCell.cellStyle = _getTitleStyle();
    
    // Fecha generación
    var dateCell = sheet.cell(CellIndex.indexByString('A2'));
    dateCell.value = TextCellValue('Generado: ${DateFormat('dd/MM/yyyy HH:mm').format(DateTime.now())}');
    
    // Estadísticas generales
    double totalMultas = fines.fold(0, (sum, f) => sum + f.monto);
    double totalPagado = payments.fold(0, (sum, p) => sum + p.montoPagado);
    double pendiente = totalMultas - totalPagado;
    int totalJugadores = members.length + tempPlayers.length;
    
    int row = 4;
    _addHeaderRow(sheet, row++, ['Concepto', 'Valor']);
    _addDataRow(sheet, row++, ['Total Multas', '\$${totalMultas.toStringAsFixed(2)}']);
    _addDataRow(sheet, row++, ['Total Pagado', '\$${totalPagado.toStringAsFixed(2)}']);
    _addDataRow(sheet, row++, ['Pendiente', '\$${pendiente.toStringAsFixed(2)}'], highlight: true);
    _addDataRow(sheet, row++, ['Total Jugadores', totalJugadores.toString()]);
    _addDataRow(sheet, row++, ['Multas Registradas', fines.length.toString()]);
    _addDataRow(sheet, row++, ['Pagos Realizados', payments.length.toString()]);
    
    // Ajustar anchos
    sheet.setColumnWidth(0, 25);
    sheet.setColumnWidth(1, 20);
  }
  
  /// Crear hoja de estadísticas por jugador
  static void _createEstadisticasSheet(
    Excel excel,
    List<Fine> fines,
    List<Payment> payments,
    List<TeamMember> members,
    List<TempPlayer> tempPlayers,
  ) {
    final sheet = excel['Estadisticas Jugadores'];
    
    // Título
    sheet.merge(CellIndex.indexByString('A1'), CellIndex.indexByString('F1'));
    var titleCell = sheet.cell(CellIndex.indexByString('A1'));
    titleCell.value = TextCellValue('ESTADISTICAS POR JUGADOR');
    titleCell.cellStyle = _getTitleStyle();
    
    // Calcular estadísticas por jugador
    Map<String, Map<String, dynamic>> stats = {};
    
    // Procesar jugadores registrados
    for (var member in members) {
      final playerFines = fines.where((f) => f.jugadorId == member.userId).toList();
      final playerPayments = payments.where((p) => p.jugadorId == member.userId).toList();
      
      double totalMultas = playerFines.fold(0, (sum, f) => sum + f.monto);
      double totalPagado = playerPayments.fold(0, (sum, p) => sum + p.montoPagado);
      
      stats[member.userId] = {
        'nombre': _removeAccents(member.userName),
        'multas': playerFines.length,
        'totalMultas': totalMultas,
        'pagos': playerPayments.length,
        'totalPagado': totalPagado,
        'pendiente': totalMultas - totalPagado,
      };
    }
    
    // Procesar jugadores temporales
    for (var temp in tempPlayers) {
      final playerFines = fines.where((f) => f.tempPlayerId == temp.id).toList();
      // Los jugadores temporales no tienen pagos
      
      double totalMultas = playerFines.fold(0, (sum, f) => sum + f.monto);
      
      stats[temp.id] = {
        'nombre': '${_removeAccents(temp.nombreCompleto)} (TEMP)',
        'multas': playerFines.length,
        'totalMultas': totalMultas,
        'pagos': 0,
        'totalPagado': 0.0,
        'pendiente': totalMultas,
      };
    }
    
    // Ordenar por pendiente descendente
    var sortedStats = stats.entries.toList()
      ..sort((a, b) => b.value['pendiente'].compareTo(a.value['pendiente']));
    
    // Encabezados
    int row = 3;
    _addHeaderRow(sheet, row++, [
      'Jugador',
      'Num. Multas',
      'Total Multas',
      'Num. Pagos',
      'Total Pagado',
      'Pendiente'
    ]);
    
    // Datos
    for (var entry in sortedStats) {
      final stat = entry.value;
      _addDataRow(sheet, row++, [
        stat['nombre'],
        stat['multas'].toString(),
        '\$${stat['totalMultas'].toStringAsFixed(2)}',
        stat['pagos'].toString(),
        '\$${stat['totalPagado'].toStringAsFixed(2)}',
        '\$${stat['pendiente'].toStringAsFixed(2)}',
      ], highlight: stat['pendiente'] > 0);
    }
    
    // Ajustar anchos
    for (int i = 0; i < 6; i++) {
      sheet.setColumnWidth(i, i == 0 ? 30 : 18);
    }
  }
  
  /// Crear hoja de detalle de multas
  static void _createMultasSheet(
    Excel excel,
    List<Fine> fines,
    List<Sanction> sanctions,
    List<TeamMember> members,
    List<TempPlayer> tempPlayers,
  ) {
    final sheet = excel['Detalle Multas'];
    
    // Título
    sheet.merge(CellIndex.indexByString('A1'), CellIndex.indexByString('E1'));
    var titleCell = sheet.cell(CellIndex.indexByString('A1'));
    titleCell.value = TextCellValue('DETALLE DE MULTAS');
    titleCell.cellStyle = _getTitleStyle();
    
    // Encabezados
    int row = 3;
    _addHeaderRow(sheet, row++, [
      'Fecha',
      'Jugador',
      'Sancion',
      'Monto',
      'Observaciones'
    ]);
    
    // Crear mapas para búsqueda rápida
    Map<String, String> memberNames = {
      for (var m in members) m.userId: _removeAccents(m.userName)
    };
    Map<String, String> tempNames = {
      for (var t in tempPlayers) t.id: '${_removeAccents(t.nombreCompleto)} (TEMP)'
    };
    Map<String, String> sanctionNames = {
      for (var s in sanctions) s.id: _removeAccents(s.nombre)
    };
    
    // Ordenar por fecha descendente
    var sortedFines = List<Fine>.from(fines)
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    
    // Datos
    for (var fine in sortedFines) {
      String jugador = fine.jugadorId != null
          ? (memberNames[fine.jugadorId] ?? 'Desconocido')
          : (tempNames[fine.tempPlayerId] ?? 'Desconocido');
      
      _addDataRow(sheet, row++, [
        DateFormat('dd/MM/yyyy').format(fine.createdAt),
        jugador,
        sanctionNames[fine.sancionId] ?? 'Desconocido',
        '\$${fine.monto.toStringAsFixed(2)}',
        fine.notas ?? '',
      ]);
    }
    
    // Ajustar anchos
    sheet.setColumnWidth(0, 15);
    sheet.setColumnWidth(1, 25);
    sheet.setColumnWidth(2, 30);
    sheet.setColumnWidth(3, 15);
    sheet.setColumnWidth(4, 40);
  }
  
  /// Crear hoja de detalle de pagos
  static void _createPagosSheet(
    Excel excel,
    List<Payment> payments,
    List<TeamMember> members,
    List<TempPlayer> tempPlayers,
  ) {
    final sheet = excel['Detalle Pagos'];
    
    // Título
    sheet.merge(CellIndex.indexByString('A1'), CellIndex.indexByString('E1'));
    var titleCell = sheet.cell(CellIndex.indexByString('A1'));
    titleCell.value = TextCellValue('DETALLE DE PAGOS');
    titleCell.cellStyle = _getTitleStyle();
    
    // Encabezados
    int row = 3;
    _addHeaderRow(sheet, row++, [
      'Fecha/Hora',
      'Jugador',
      'Monto',
      'Registrado Por',
      'Observaciones'
    ]);
    
    // Crear mapas para búsqueda rápida
    Map<String, String> memberNames = {
      for (var m in members) m.userId: _removeAccents(m.userName)
    };
    Map<String, String> tempNames = {
      for (var t in tempPlayers) t.id: '${_removeAccents(t.nombreCompleto)} (TEMP)'
    };
    
    // Ordenar por fecha descendente
    var sortedPayments = List<Payment>.from(payments)
      ..sort((a, b) => b.fechaPago.compareTo(a.fechaPago));
    
    // Datos
    for (var payment in sortedPayments) {
      // jugadorId es el uid si es miembro, el id del temporal si lo es,
      // o '' si el jugador se fue (queda su nombre desnormalizado).
      String jugador = memberNames[payment.jugadorId] ??
          tempNames[payment.jugadorId] ??
          (payment.jugadorName.isNotEmpty ? payment.jugadorName : 'Desconocido');
      
      String registradoPor = memberNames[payment.registradoPor] ?? 'Desconocido';
      
      _addDataRow(sheet, row++, [
        DateFormat('dd/MM/yyyy HH:mm').format(payment.fechaPago),
        jugador,
        '\$${payment.montoPagado.toStringAsFixed(2)}',
        registradoPor,
        payment.notas ?? '',
      ]);
    }
    
    // Ajustar anchos
    sheet.setColumnWidth(0, 18);
    sheet.setColumnWidth(1, 25);
    sheet.setColumnWidth(2, 15);
    sheet.setColumnWidth(3, 20);
    sheet.setColumnWidth(4, 40);
  }
  
  /// Agregar fila de encabezado
  static void _addHeaderRow(Sheet sheet, int rowIndex, List<String> values) {
    for (int i = 0; i < values.length; i++) {
      var cell = sheet.cell(CellIndex.indexByColumnRow(columnIndex: i, rowIndex: rowIndex));
      cell.value = TextCellValue(values[i]);
      cell.cellStyle = _getHeaderStyle();
    }
  }
  
  /// Agregar fila de datos
  static void _addDataRow(Sheet sheet, int rowIndex, List<String> values, {bool highlight = false}) {
    for (int i = 0; i < values.length; i++) {
      var cell = sheet.cell(CellIndex.indexByColumnRow(columnIndex: i, rowIndex: rowIndex));
      cell.value = TextCellValue(values[i]);
      if (highlight) {
        cell.cellStyle = _getHighlightStyle();
      } else {
        cell.cellStyle = _getDataStyle();
      }
    }
  }
  
  /// Estilo para título
  static CellStyle _getTitleStyle() {
    return CellStyle(
      bold: true,
      fontSize: 16,
      horizontalAlign: HorizontalAlign.Center,
      verticalAlign: VerticalAlign.Center,
      backgroundColorHex: ExcelColor.blue,
      fontColorHex: ExcelColor.white,
    );
  }
  
  /// Estilo para encabezados
  static CellStyle _getHeaderStyle() {
    return CellStyle(
      bold: true,
      fontSize: 12,
      horizontalAlign: HorizontalAlign.Center,
      verticalAlign: VerticalAlign.Center,
      backgroundColorHex: ExcelColor.grey,
      fontColorHex: ExcelColor.black,
    );
  }
  
  /// Estilo para datos
  static CellStyle _getDataStyle() {
    return CellStyle(
      fontSize: 11,
      horizontalAlign: HorizontalAlign.Left,
      verticalAlign: VerticalAlign.Center,
    );
  }
  
  /// Estilo para datos resaltados
  static CellStyle _getHighlightStyle() {
    return CellStyle(
      fontSize: 11,
      bold: true,
      horizontalAlign: HorizontalAlign.Left,
      verticalAlign: VerticalAlign.Center,
      backgroundColorHex: ExcelColor.yellow,
    );
  }
  
  /// Eliminar acentos y caracteres especiales
  static String _removeAccents(String text) {
    const withAccents = 'áàâäãåéèêëíìîïóòôöõúùûüñçÁÀÂÄÃÅÉÈÊËÍÌÎÏÓÒÔÖÕÚÙÛÜÑÇ';
    const withoutAccents = 'aaaaaaeeeeiiiiooooouuuuncAAAAAEEEEIIIIOOOOOUUUUNC';
    
    String result = text;
    for (int i = 0; i < withAccents.length; i++) {
      result = result.replaceAll(withAccents[i], withoutAccents[i]);
    }
    return result;
  }
}
