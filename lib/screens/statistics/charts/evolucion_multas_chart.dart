import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../../../providers/team_provider.dart';

class EvolucionMultasChart extends StatefulWidget {
  const EvolucionMultasChart({Key? key}) : super(key: key);

  @override
  State<EvolucionMultasChart> createState() => _EvolucionMultasChartState();
}

class _EvolucionMultasChartState extends State<EvolucionMultasChart> {
  bool _isLoading = true;
  List<MapEntry<DateTime, double>> _data = [];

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
          .collection('fines')
          .where('teamId', isEqualTo: teamId)
          .get();

      Map<String, double> tempData = {};

      for (var doc in snapshot.docs) {
        final data = doc.data();
        final createdAt = (data['createdAt'] as Timestamp?)?.toDate();
        final monto = (data['monto'] as num?)?.toDouble() ?? 0.0;

        if (createdAt != null) {
          final monthKey = DateFormat('yyyy-MM').format(createdAt);
          tempData[monthKey] = (tempData[monthKey] ?? 0) + monto;
        }
      }

      // Convertir a lista ordenada por fecha
      List<MapEntry<DateTime, double>> sortedData = [];
      for (var entry in tempData.entries) {
        try {
          final date = DateTime.parse('${entry.key}-01');
          sortedData.add(MapEntry(date, entry.value));
        } catch (e) {
          print('Error parsing date: ${entry.key}');
        }
      }
      sortedData.sort((a, b) => a.key.compareTo(b.key));

      setState(() {
        _data = sortedData;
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
        title: const Text('Evolución en el Tiempo'),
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
                        'Evolución de multas mes a mes',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 24),
                      SizedBox(
                        height: 300,
                        child: LineChart(
                          LineChartData(
                            gridData: FlGridData(
                              show: true,
                              drawVerticalLine: true,
                              horizontalInterval: _getMaxValue() / 5,
                            ),
                            titlesData: FlTitlesData(
                              show: true,
                              bottomTitles: AxisTitles(
                                sideTitles: SideTitles(
                                  showTitles: true,
                                  reservedSize: 30,
                                  getTitlesWidget: (value, meta) {
                                    if (value.toInt() >= 0 && value.toInt() < _data.length) {
                                      final date = _data[value.toInt()].key;
                                      return Padding(
                                        padding: const EdgeInsets.only(top: 8.0),
                                        child: Text(
                                          DateFormat('MMM').format(date),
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
                            borderData: FlBorderData(
                              show: true,
                              border: Border.all(color: Colors.grey.shade300),
                            ),
                            minX: 0,
                            maxX: _data.isEmpty ? 1 : _data.length.toDouble() - 1,
                            minY: 0,
                            maxY: _getMaxValue() * 1.2,
                            lineBarsData: [
                              LineChartBarData(
                                spots: _data.asMap().entries.map((entry) {
                                  return FlSpot(
                                    entry.key.toDouble(),
                                    entry.value.value,
                                  );
                                }).toList(),
                                isCurved: true,
                                color: Colors.purple,
                                barWidth: 3,
                                isStrokeCapRound: true,
                                dotData: const FlDotData(show: true),
                                belowBarData: BarAreaData(
                                  show: true,
                                  color: Colors.purple.withOpacity(0.1),
                                ),
                              ),
                            ],
                            lineTouchData: LineTouchData(
                              touchTooltipData: LineTouchTooltipData(
                                getTooltipItems: (touchedSpots) {
                                  return touchedSpots.map((spot) {
                                    final index = spot.x.toInt();
                                    if (index >= 0 && index < _data.length) {
                                      final date = _data[index].key;
                                      final value = spot.y;
                                      return LineTooltipItem(
                                        '${DateFormat('MMM yyyy').format(date)}\n${value.toStringAsFixed(2)}€',
                                        const TextStyle(color: Colors.white),
                                      );
                                    }
                                    return null;
                                  }).toList();
                                },
                              ),
                            ),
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
                            final entry = _data[index];
                            return ListTile(
                              leading: CircleAvatar(
                                backgroundColor: Colors.purple,
                                child: Icon(
                                  Icons.calendar_month,
                                  color: Colors.white,
                                  size: 20,
                                ),
                              ),
                              title: Text(DateFormat('MMMM yyyy').format(entry.key)),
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

  double _getMaxValue() {
    if (_data.isEmpty) return 100;
    return _data.map((e) => e.value).reduce((a, b) => a > b ? a : b);
  }
}
