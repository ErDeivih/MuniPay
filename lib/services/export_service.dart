import 'dart:convert';
import 'package:csv/csv.dart';
import 'package:intl/intl.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:share_plus/share_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'dart:io';
import '../models/models.dart';
import '../utils/logger.dart';

// Importación condicional para web
import 'export_service_web.dart' if (dart.library.io) 'export_service_mobile.dart' as platform;

class ExportService {
  /// Exporta las multas a formato CSV
  Future<String> exportFinesToCSV(List<Fine> fines) async {
    List<List<dynamic>> rows = [
      [
        'Fecha',
        'Jugador',
        'Sanción',
        'Monto Total',
        'Monto Pagado',
        'Monto Pendiente',
        'Estado',
        'Notas',
        'Creado Por'
      ]
    ];

    for (var fine in fines) {
      rows.add([
        DateFormat('dd/MM/yyyy HH:mm').format(fine.createdAt),
        fine.jugadorName,
        fine.sancionName.isEmpty ? 'Multa manual' : fine.sancionName,
        fine.monto.toStringAsFixed(2),
        fine.montoPagado.toStringAsFixed(2),
        fine.montoPendiente.toStringAsFixed(2),
        fine.estado.toUpperCase(),
        fine.notas ?? '',
        fine.creadoPor,
      ]);
    }

    String csv = const ListToCsvConverter().convert(rows);
    return csv;
  }

  /// Exporta los pagos a formato CSV
  Future<String> exportPaymentsToCSV(List<Payment> payments) async {
    List<List<dynamic>> rows = [
      [
        'Fecha de Pago',
        'Jugador',
        'Monto Pagado',
        'Registrado Por',
        'Notas'
      ]
    ];

    for (var payment in payments) {
      rows.add([
        DateFormat('dd/MM/yyyy HH:mm').format(payment.fechaPago),
        payment.jugadorName,
        payment.montoPagado.toStringAsFixed(2),
        payment.registradoPor,
        payment.notas ?? '',
      ]);
    }

    String csv = const ListToCsvConverter().convert(rows);
    return csv;
  }

  /// Exporta resumen completo con estadísticas agrupadas
  Future<String> exportSummaryToCSV(
    List<Fine> fines,
    List<Payment> payments,
    String teamName,
  ) async {
    // Quitar tildes para mejor compatibilidad
    String removeAccents(String str) {
      const accents = 'ÁÉÍÓÚáéíóúÑñ';
      const withoutAccents = 'AEIOUaeiouNn';
      String result = str;
      for (int i = 0; i < accents.length; i++) {
        result = result.replaceAll(accents[i], withoutAccents[i]);
      }
      return result;
    }

    // Calcular estadísticas generales
    double totalDeuda = fines.fold(0.0, (sum, fine) => sum + fine.monto);
    double totalPagado = fines.fold(0.0, (sum, fine) => sum + fine.montoPagado);
    double totalPendiente = fines.fold(0.0, (sum, fine) => sum + fine.montoPendiente);
    int multasPendientes = fines.where((f) => f.estado == 'pendiente').length;
    int multasParciales = fines.where((f) => f.estado == 'parcial').length;
    int multasPagadas = fines.where((f) => f.estado == 'pagada').length;

    // Agrupar por jugador
    Map<String, Map<String, dynamic>> statsByPlayer = {};
    for (var fine in fines) {
      if (!statsByPlayer.containsKey(fine.jugadorName)) {
        statsByPlayer[fine.jugadorName] = {
          'totalMultas': 0,
          'deudaTotal': 0.0,
          'pagadoTotal': 0.0,
          'pendienteTotal': 0.0,
        };
      }
      statsByPlayer[fine.jugadorName]!['totalMultas'] += 1;
      statsByPlayer[fine.jugadorName]!['deudaTotal'] += fine.monto;
      statsByPlayer[fine.jugadorName]!['pagadoTotal'] += fine.montoPagado;
      statsByPlayer[fine.jugadorName]!['pendienteTotal'] += fine.montoPendiente;
    }

    List<List<dynamic>> rows = [
      ['=== REPORTE FINANCIERO DEL EQUIPO ==='],
      ['Equipo:', removeAccents(teamName)],
      ['Fecha de generacion:', DateFormat('dd/MM/yyyy HH:mm').format(DateTime.now())],
      [''],
      [''],
      ['========================================'],
      ['   RESUMEN GENERAL'],
      ['========================================'],
      [''],
      ['Concepto', 'Cantidad', 'Importe'],
      ['Total multas generadas', fines.length, '\$${totalDeuda.toStringAsFixed(2)}'],
      ['Total pagado', payments.length, '\$${totalPagado.toStringAsFixed(2)}'],
      ['Total pendiente', '-', '\$${totalPendiente.toStringAsFixed(2)}'],
      [''],
      ['Estado de multas:'],
      ['  - Pagadas', multasPagadas],
      ['  - Parciales', multasParciales],
      ['  - Pendientes', multasPendientes],
      [''],
      [''],
      ['========================================'],
      ['   ESTADISTICAS POR JUGADOR'],
      ['========================================'],
      [''],
      ['Jugador', 'Num. Multas', 'Deuda Total', 'Pagado', 'Pendiente'],
    ];

    // Ordenar jugadores por deuda pendiente (mayor a menor)
    var sortedPlayers = statsByPlayer.entries.toList()
      ..sort((a, b) => (b.value['pendienteTotal'] as double).compareTo(a.value['pendienteTotal'] as double));

    for (var entry in sortedPlayers) {
      rows.add([
        removeAccents(entry.key),
        entry.value['totalMultas'],
        '\$${(entry.value['deudaTotal'] as double).toStringAsFixed(2)}',
        '\$${(entry.value['pagadoTotal'] as double).toStringAsFixed(2)}',
        '\$${(entry.value['pendienteTotal'] as double).toStringAsFixed(2)}',
      ]);
    }

    // Totales
    rows.add(['']);
    rows.add([
      'TOTALES',
      fines.length,
      '\$${totalDeuda.toStringAsFixed(2)}',
      '\$${totalPagado.toStringAsFixed(2)}',
      '\$${totalPendiente.toStringAsFixed(2)}',
    ]);

    rows.add(['']);
    rows.add(['']);
    rows.add(['========================================']);
    rows.add(['   DETALLE COMPLETO DE MULTAS']);
    rows.add(['========================================']);
    rows.add(['']);
    rows.add([
      'Fecha',
      'Jugador',
      'Sancion',
      'Monto Total',
      'Pagado',
      'Pendiente',
      'Estado',
      'Notas',
    ]);

    // Ordenar multas por fecha (más recientes primero)
    var sortedFines = List<Fine>.from(fines)
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    for (var fine in sortedFines) {
      rows.add([
        DateFormat('dd/MM/yyyy HH:mm').format(fine.createdAt),
        removeAccents(fine.jugadorName),
        removeAccents(fine.sancionName.isEmpty ? 'Multa manual' : fine.sancionName),
        '\$${fine.monto.toStringAsFixed(2)}',
        '\$${fine.montoPagado.toStringAsFixed(2)}',
        '\$${fine.montoPendiente.toStringAsFixed(2)}',
        fine.estado.toUpperCase(),
        removeAccents(fine.notas ?? ''),
      ]);
    }

    rows.add(['']);
    rows.add(['']);
    rows.add(['========================================']);
    rows.add(['   DETALLE COMPLETO DE PAGOS']);
    rows.add(['========================================']);
    rows.add(['']);
    rows.add(['Fecha', 'Jugador', 'Monto Pagado', 'Registrado Por', 'Notas']);

    // Ordenar pagos por fecha (más recientes primero)
    var sortedPayments = List<Payment>.from(payments)
      ..sort((a, b) => b.fechaPago.compareTo(a.fechaPago));

    for (var payment in sortedPayments) {
      rows.add([
        DateFormat('dd/MM/yyyy HH:mm').format(payment.fechaPago),
        removeAccents(payment.jugadorName),
        '\$${payment.montoPagado.toStringAsFixed(2)}',
        removeAccents(payment.registradoPor),
        removeAccents(payment.notas ?? ''),
      ]);
    }

    rows.add(['']);
    rows.add(['']);
    rows.add(['========================================']);
    rows.add(['Fin del reporte']);
    rows.add(['========================================']);

    String csv = const ListToCsvConverter().convert(rows);
    return csv;
  }

  /// Guarda el CSV y lo descarga/comparte según la plataforma
  Future<void> shareCSV(String csv, String filename) async {
    try {
      Logger.debug('Exportando CSV: $filename', 'EXPORT');
      
      if (kIsWeb) {
        // En web, usar descarga directa
        await platform.downloadCSV(csv, filename);
      } else {
        // En móvil/desktop, usar share o guardar archivo
        final directory = await getTemporaryDirectory();
        final file = File('${directory.path}/$filename');
        await file.writeAsString(csv, encoding: utf8);
        
        // Intentar compartir el archivo
        await Share.shareXFiles(
          [XFile(file.path)],
          subject: 'Exportar datos',
          text: 'Archivo CSV exportado: $filename',
        );
      }
      
      Logger.info('Archivo CSV procesado exitosamente');
    } catch (e) {
      Logger.error('Error exportando CSV', error: e, tag: 'EXPORT');
      rethrow;
    }
  }

  /// Genera un nombre de archivo único con timestamp
  String generateFilename(String prefix) {
    final timestamp = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
    return '${prefix}_$timestamp.csv';
  }
}
