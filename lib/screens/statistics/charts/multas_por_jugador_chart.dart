import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:provider/provider.dart';
import '../../../providers/team_provider.dart';
import '../../../services/stats_aggregation_service.dart';
import '../../../models/team_stats.dart';

class MultasPorJugadorChart extends StatefulWidget {
  const MultasPorJugadorChart({Key? key}) : super(key: key);

  @override
  State<MultasPorJugadorChart> createState() => _MultasPorJugadorChartState();
}

class _MultasPorJugadorChartState extends State<MultasPorJugadorChart> {
  final StatsAggregationService _statsService = StatsAggregationService();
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

      // ✅ OPTIMIZACIÓN: Leer 1 doc (teamStats) en lugar de 500+ (todas las multas)
      final stats = await _statsService.getTeamStats(teamId);

      if (stats == null) {
        setState(() {
          _isLoading = false;
        });
        return;
      }

      // Convertir PlayerStats a Map<String, double>
      Map<String, double> tempData = {};
      stats.playerStats.forEach((playerId, playerStat) {
        tempData[playerStat.playerName] = playerStat.finesAmount;
      });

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
        title: const Text('Multas por Jugador'),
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
                        'Total de multas por jugador',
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
                                  final jugador = _data.keys.elementAt(groupIndex);
                                  return BarTooltipItem(
                                    '$jugador\n${rod.toY.toStringAsFixed(2)}€',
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
                                    toY: entry.value,
                                    color: Colors.blue,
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
                      // Lista detallada
                      Card(
                        child: ListView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: _data.length,
                          itemBuilder: (context, index) {
                            final entry = _data.entries.elementAt(index);
                            return ListTile(
                              leading: CircleAvatar(
                                backgroundColor: Colors.blue,
                                child: Text('${index + 1}'),
                              ),
                              title: Text(entry.key),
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
