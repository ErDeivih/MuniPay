import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:provider/provider.dart';
import '../../../providers/team_provider.dart';

class GastosConceptoChart extends StatefulWidget {
  const GastosConceptoChart({Key? key}) : super(key: key);

  @override
  State<GastosConceptoChart> createState() => _GastosConceptoChartState();
}

class _GastosConceptoChartState extends State<GastosConceptoChart> {
  bool _isLoading = true;
  Map<String, double> _data = {};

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

      final snapshot = await FirebaseFirestore.instance
          .collection('expenses')
          .where('teamId', isEqualTo: teamId)
          .get();

      Map<String, double> tempData = {};

      for (var doc in snapshot.docs) {
        final data = doc.data();
        final concepto = data['concepto'] as String? ?? 'Sin especificar';
        final monto = (data['monto'] as num?)?.toDouble() ?? 0.0;

        tempData[concepto] = (tempData[concepto] ?? 0) + monto;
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
        title: const Text('Gastos por Concepto'),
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
                        'Distribución de gastos por categoría',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 24),
                      SizedBox(
                        height: 400,
                        child: BarChart(
                          BarChartData(
                            alignment: BarChartAlignment.spaceAround,
                            maxY: _data.values.isEmpty ? 100 : _data.values.reduce((a, b) => a > b ? a : b) * 1.2,
                            barTouchData: BarTouchData(
                              enabled: true,
                              touchTooltipData: BarTouchTooltipData(
                                getTooltipItem: (group, groupIndex, rod, rodIndex) {
                                  final concepto = _data.keys.elementAt(groupIndex);
                                  return BarTooltipItem(
                                    '$concepto\n${rod.toY.toStringAsFixed(2)}€',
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
                                      final concepto = _data.keys.elementAt(value.toInt());
                                      // Acortar el texto si es muy largo
                                      final displayText = concepto.length > 10
                                          ? '${concepto.substring(0, 10)}...'
                                          : concepto;
                                      return Padding(
                                        padding: const EdgeInsets.only(top: 8.0),
                                        child: Transform.rotate(
                                          angle: -0.5,
                                          child: Text(
                                            displayText,
                                            style: const TextStyle(fontSize: 10),
                                          ),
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
                                    toY: entry.value,
                                    color: Colors.red.shade400,
                                    width: 20,
                                    borderRadius: const BorderRadius.only(
                                      topLeft: Radius.circular(6),
                                      topRight: Radius.circular(6),
                                    ),
                                  ),
                                ],
                              );
                            }).toList(),
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),
                      // Resumen total
                      Card(
                        color: Colors.red.shade50,
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'Total Gastado:',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                '${_data.values.fold(0.0, (a, b) => a + b).toStringAsFixed(2)}€',
                                style: TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.red.shade700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      // Lista detallada
                      Card(
                        child: ListView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: _data.length,
                          itemBuilder: (context, index) {
                            final entry = _data.entries.elementAt(index);
                            final total = _data.values.fold(0.0, (a, b) => a + b);
                            final percentage = total > 0 
                                ? (entry.value / total * 100).toStringAsFixed(1)
                                : '0.0';
                            return ListTile(
                              leading: CircleAvatar(
                                backgroundColor: Colors.red.shade400,
                                child: Text(
                                  '${index + 1}',
                                  style: const TextStyle(color: Colors.white),
                                ),
                              ),
                              title: Text(entry.key),
                              subtitle: Text('$percentage% del total'),
                              trailing: Text(
                                '${entry.value.toStringAsFixed(2)}€',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                ),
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
}
