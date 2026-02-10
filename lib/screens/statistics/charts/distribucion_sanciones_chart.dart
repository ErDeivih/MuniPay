import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:provider/provider.dart';
import '../../../providers/team_provider.dart';
import '../../../services/stats_aggregation_service.dart';

class DistribucionSancionesChart extends StatefulWidget {
  const DistribucionSancionesChart({Key? key}) : super(key: key);

  @override
  State<DistribucionSancionesChart> createState() => _DistribucionSancionesChartState();
}

class _DistribucionSancionesChartState extends State<DistribucionSancionesChart> {
  final StatsAggregationService _statsService = StatsAggregationService();
  bool _isLoading = true;
  Map<String, int> _data = {};
  int _touchedIndex = -1;

  final List<Color> _colors = [
    Colors.blue,
    Colors.green,
    Colors.orange,
    Colors.purple,
    Colors.red,
    Colors.teal,
    Colors.pink,
    Colors.amber,
    Colors.indigo,
    Colors.cyan,
  ];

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

      // Construir datos a partir de SanctionStats
      Map<String, int> tempData = {};
      stats.sanctionStats.forEach((sancionId, sancionStat) {
        tempData[sancionStat.sanctionName] = sancionStat.count;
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
        title: const Text('Distribución de Sanciones'),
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
                        'Frecuencia de cada tipo de sanción',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 24),
                      SizedBox(
                        height: 300,
                        child: PieChart(
                          PieChartData(
                            pieTouchData: PieTouchData(
                              touchCallback: (FlTouchEvent event, pieTouchResponse) {
                                setState(() {
                                  if (!event.isInterestedForInteractions ||
                                      pieTouchResponse == null ||
                                      pieTouchResponse.touchedSection == null) {
                                    _touchedIndex = -1;
                                    return;
                                  }
                                  _touchedIndex = pieTouchResponse
                                      .touchedSection!.touchedSectionIndex;
                                });
                              },
                            ),
                            borderData: FlBorderData(show: false),
                            sectionsSpace: 2,
                            centerSpaceRadius: 40,
                            sections: _data.entries.map((entry) {
                              final index = _data.keys.toList().indexOf(entry.key);
                              final isTouched = index == _touchedIndex;
                              final fontSize = isTouched ? 16.0 : 12.0;
                              final radius = isTouched ? 110.0 : 100.0;
                              final total = _data.values.reduce((a, b) => a + b);
                              final percentage = (entry.value / total * 100).toStringAsFixed(1);

                              return PieChartSectionData(
                                color: _colors[index % _colors.length],
                                value: entry.value.toDouble(),
                                title: '$percentage%',
                                radius: radius,
                                titleStyle: TextStyle(
                                  fontSize: fontSize,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),
                      // Leyenda
                      Wrap(
                        spacing: 16,
                        runSpacing: 8,
                        children: _data.entries.map((entry) {
                          final index = _data.keys.toList().indexOf(entry.key);
                          return _buildLegendItem(
                            entry.key,
                            _colors[index % _colors.length],
                            entry.value,
                          );
                        }).toList(),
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
                            final total = _data.values.reduce((a, b) => a + b);
                            final percentage = (entry.value / total * 100).toStringAsFixed(1);
                            return ListTile(
                              leading: Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  color: _colors[index % _colors.length],
                                  shape: BoxShape.circle,
                                ),
                                child: Center(
                                  child: Text(
                                    '${entry.value}',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ),
                              title: Text(entry.key),
                              trailing: Text(
                                '$percentage%',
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

  Widget _buildLegendItem(String label, Color color, int value) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 16,
          height: 16,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 8),
        Text('$label ($value)'),
      ],
    );
  }
}
