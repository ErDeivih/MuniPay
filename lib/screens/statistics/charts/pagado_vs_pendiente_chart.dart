import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:provider/provider.dart';
import '../../../providers/team_provider.dart';

class PagadoVsPendienteChart extends StatefulWidget {
  const PagadoVsPendienteChart({Key? key}) : super(key: key);

  @override
  State<PagadoVsPendienteChart> createState() => _PagadoVsPendienteChartState();
}

class _PagadoVsPendienteChartState extends State<PagadoVsPendienteChart> {
  bool _isLoading = true;
  Map<String, Map<String, double>> _data = {};

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    try {
      final teamProvider = Provider.of<TeamProvider>(context, listen: false);
      final teamId = teamProvider.currentTeam?.id;

      if (teamId == null) return;

      // Cargar multas
      final finesSnapshot = await FirebaseFirestore.instance
          .collection('fines')
          .where('teamId', isEqualTo: teamId)
          .get();

      Map<String, double> multasPorJugador = {};

      for (var doc in finesSnapshot.docs) {
        final data = doc.data();
        final jugadorName = data['jugadorName'] as String? ?? 'Sin nombre';
        final monto = (data['monto'] as num?)?.toDouble() ?? 0.0;

        multasPorJugador[jugadorName] = (multasPorJugador[jugadorName] ?? 0) + monto;
      }

      // Cargar pagos
      final paymentsSnapshot = await FirebaseFirestore.instance
          .collection('payments')
          .where('teamId', isEqualTo: teamId)
          .get();

      Map<String, double> pagadoPorJugador = {};

      for (var doc in paymentsSnapshot.docs) {
        final data = doc.data();
        final jugadorName = data['jugadorName'] as String? ?? 'Sin nombre';
        final monto = (data['montoPagado'] as num?)?.toDouble() ?? 0.0;

        pagadoPorJugador[jugadorName] = (pagadoPorJugador[jugadorName] ?? 0) + monto;
      }

      // Combinar datos
      Map<String, Map<String, double>> tempData = {};
      final jugadores = {...multasPorJugador.keys, ...pagadoPorJugador.keys};

      for (var jugador in jugadores) {
        final multas = multasPorJugador[jugador] ?? 0;
        final pagado = pagadoPorJugador[jugador] ?? 0;
        final pendiente = multas - pagado;

        tempData[jugador] = {
          'pagado': pagado,
          'pendiente': pendiente > 0 ? pendiente : 0,
        };
      }

      setState(() {
        _data = tempData;
        _isLoading = false;
      });
    } catch (e) {
      print('Error loading data: $e');
      setState(() {
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pagado vs Pendiente'),
        backgroundColor: Theme.of(context).primaryColor,
        foregroundColor: Colors.white,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _data.isEmpty
              ? const Center(
                  child: Text(
                    'No hay datos para mostrar',
                    style: TextStyle(fontSize: 18, color: Colors.grey),
                  ),
                )
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      const Text(
                        'Comparación de pagado y pendiente por jugador',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 24),
                      // Leyenda
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          _buildLegendItem('Pagado', Colors.green),
                          const SizedBox(width: 20),
                          _buildLegendItem('Pendiente', Colors.red),
                        ],
                      ),
                      const SizedBox(height: 24),
                      SizedBox(
                        height: 400,
                        child: BarChart(
                          BarChartData(
                            alignment: BarChartAlignment.spaceAround,
                            maxY: _getMaxValue() * 1.2,
                            barTouchData: BarTouchData(
                              enabled: true,
                              touchTooltipData: BarTouchTooltipData(
                                getTooltipItem: (group, groupIndex, rod, rodIndex) {
                                  final jugador = _data.keys.elementAt(groupIndex);
                                  final tipo = rodIndex == 0 ? 'Pagado' : 'Pendiente';
                                  return BarTooltipItem(
                                    '$jugador\n$tipo: ${rod.toY.toStringAsFixed(2)}€',
                                    const TextStyle(color: Colors.white),
                                  );
                                },
                              ),
                            ),
                            titlesData: FlTitlesData(
                              show: true,
                              bottomTitles: AxisTitles(
                                sideTitles: SideTitles(
                                  showTitles: true,
                                  getTitlesWidget: (value, meta) {
                                    if (value.toInt() >= 0 && value.toInt() < _data.length) {
                                      final nombre = _data.keys.elementAt(value.toInt());
                                      return Padding(
                                        padding: const EdgeInsets.only(top: 8.0),
                                        child: Text(
                                          nombre.split(' ').first,
                                          style: const TextStyle(fontSize: 10),
                                        ),
                                      );
                                    }
                                    return const Text('');
                                  },
                                ),
                              ),
                              leftTitles: AxisTitles(
                                sideTitles: SideTitles(
                                  showTitles: true,
                                  reservedSize: 40,
                                  getTitlesWidget: (value, meta) {
                                    return Text(
                                      '${value.toInt()}€',
                                      style: const TextStyle(fontSize: 10),
                                    );
                                  },
                                ),
                              ),
                              topTitles: const AxisTitles(
                                sideTitles: SideTitles(showTitles: false),
                              ),
                              rightTitles: const AxisTitles(
                                sideTitles: SideTitles(showTitles: false),
                              ),
                            ),
                            borderData: FlBorderData(show: false),
                            barGroups: _data.entries.map((entry) {
                              final index = _data.keys.toList().indexOf(entry.key);
                              return BarChartGroupData(
                                x: index,
                                barRods: [
                                  BarChartRodData(
                                    toY: entry.value['pagado'] ?? 0,
                                    color: Colors.green,
                                    width: 15,
                                    borderRadius: const BorderRadius.only(
                                      topLeft: Radius.circular(4),
                                      topRight: Radius.circular(4),
                                    ),
                                  ),
                                  BarChartRodData(
                                    toY: entry.value['pendiente'] ?? 0,
                                    color: Colors.red,
                                    width: 15,
                                    borderRadius: const BorderRadius.only(
                                      topLeft: Radius.circular(4),
                                      topRight: Radius.circular(4),
                                    ),
                                  ),
                                ],
                              );
                            }).toList(),
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),
                      // Lista detallada
                      Card(
                        child: ListView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: _data.length,
                          itemBuilder: (context, index) {
                            final entry = _data.entries.elementAt(index);
                            final pagado = entry.value['pagado'] ?? 0;
                            final pendiente = entry.value['pendiente'] ?? 0;
                            return ListTile(
                              title: Text(entry.key),
                              subtitle: Row(
                                children: [
                                  Text(
                                    'Pagado: ${pagado.toStringAsFixed(2)}€',
                                    style: const TextStyle(color: Colors.green),
                                  ),
                                  const SizedBox(width: 16),
                                  Text(
                                    'Pendiente: ${pendiente.toStringAsFixed(2)}€',
                                    style: const TextStyle(color: Colors.red),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
    );
  }

  double _getMaxValue() {
    double max = 0;
    for (var entry in _data.values) {
      final pagado = entry['pagado'] ?? 0;
      final pendiente = entry['pendiente'] ?? 0;
      if (pagado > max) max = pagado;
      if (pendiente > max) max = pendiente;
    }
    return max == 0 ? 100 : max;
  }

  Widget _buildLegendItem(String label, Color color) {
    return Row(
      children: [
        Container(
          width: 16,
          height: 16,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(4),
          ),
        ),
        const SizedBox(width: 8),
        Text(label),
      ],
    );
  }
}
