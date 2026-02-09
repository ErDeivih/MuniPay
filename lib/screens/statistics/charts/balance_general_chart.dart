import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:provider/provider.dart';
import '../../../providers/team_provider.dart';

class BalanceGeneralChart extends StatefulWidget {
  const BalanceGeneralChart({Key? key}) : super(key: key);

  @override
  State<BalanceGeneralChart> createState() => _BalanceGeneralChartState();
}

class _BalanceGeneralChartState extends State<BalanceGeneralChart> {
  bool _isLoading = true;
  double _totalMultas = 0;
  double _totalPagado = 0;
  double _totalGastos = 0;
  double _pendiente = 0;
  double _saldo = 0;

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

      double totalMultas = 0;
      for (var doc in finesSnapshot.docs) {
        final data = doc.data();
        final monto = (data['monto'] as num?)?.toDouble() ?? 0.0;
        totalMultas += monto;
      }

      // Cargar pagos
      final paymentsSnapshot = await FirebaseFirestore.instance
          .collection('payments')
          .where('teamId', isEqualTo: teamId)
          .get();

      double totalPagado = 0;
      for (var doc in paymentsSnapshot.docs) {
        final data = doc.data();
        final monto = (data['montoPagado'] as num?)?.toDouble() ?? 0.0;
        totalPagado += monto;
      }

      // Cargar gastos
      final expensesSnapshot = await FirebaseFirestore.instance
          .collection('expenses')
          .where('teamId', isEqualTo: teamId)
          .get();

      double totalGastos = 0;
      for (var doc in expensesSnapshot.docs) {
        final data = doc.data();
        final monto = (data['monto'] as num?)?.toDouble() ?? 0.0;
        totalGastos += monto;
      }

      setState(() {
        _totalMultas = totalMultas;
        _totalPagado = totalPagado;
        _totalGastos = totalGastos;
        _pendiente = totalMultas - totalPagado;
        _saldo = totalPagado - totalGastos;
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
        title: const Text('Balance General'),
        backgroundColor: Theme.of(context).primaryColor,
        foregroundColor: Colors.white,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  const Text(
                    'Resumen financiero del equipo',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 24),

                  // Cards resumen
                  GridView.count(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    crossAxisCount: 2,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    childAspectRatio: 1.5,
                    children: [
                      _buildSummaryCard(
                        'Total Multas',
                        _totalMultas,
                        Colors.blue,
                        Icons.gavel,
                      ),
                      _buildSummaryCard(
                        'Total Pagado',
                        _totalPagado,
                        Colors.green,
                        Icons.payments,
                      ),
                      _buildSummaryCard(
                        'Total Gastos',
                        _totalGastos,
                        Colors.red,
                        Icons.shopping_cart,
                      ),
                      _buildSummaryCard(
                        'Pendiente',
                        _pendiente,
                        _pendiente > 0 ? Colors.orange : Colors.grey,
                        Icons.pending,
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),

                  // Saldo actual
                  Card(
                    color: _saldo >= 0 ? Colors.green.shade50 : Colors.red.shade50,
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                _saldo >= 0 ? Icons.trending_up : Icons.trending_down,
                                color: _saldo >= 0 ? Colors.green : Colors.red,
                                size: 32,
                              ),
                              const SizedBox(width: 12),
                              const Text(
                                'Saldo Actual',
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            '${_saldo.toStringAsFixed(2)}€',
                            style: TextStyle(
                              fontSize: 36,
                              fontWeight: FontWeight.bold,
                              color: _saldo >= 0 ? Colors.green.shade700 : Colors.red.shade700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Ingresos - Gastos',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey.shade600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Gráfica de barras comparativa
                  const Text(
                    'Comparación visual',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    height: 300,
                    child: BarChart(
                      BarChartData(
                        alignment: BarChartAlignment.spaceAround,
                        maxY: [_totalMultas, _totalPagado, _totalGastos].reduce((a, b) => a > b ? a : b) * 1.2,
                        barTouchData: BarTouchData(
                          enabled: true,
                          touchTooltipData: BarTouchTooltipData(
                            getTooltipItem: (group, groupIndex, rod, rodIndex) {
                              final labels = ['Multas', 'Pagado', 'Gastos'];
                              return BarTooltipItem(
                                '${labels[groupIndex]}\n${rod.toY.toStringAsFixed(2)}€',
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
                                const labels = ['Multas', 'Pagado', 'Gastos'];
                                if (value.toInt() >= 0 && value.toInt() < labels.length) {
                                  return Padding(
                                    padding: const EdgeInsets.only(top: 8.0),
                                    child: Text(
                                      labels[value.toInt()],
                                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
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
                              reservedSize: 50,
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
                        barGroups: [
                          BarChartGroupData(
                            x: 0,
                            barRods: [
                              BarChartRodData(
                                toY: _totalMultas,
                                color: Colors.blue,
                                width: 40,
                                borderRadius: const BorderRadius.only(
                                  topLeft: Radius.circular(6),
                                  topRight: Radius.circular(6),
                                ),
                              ),
                            ],
                          ),
                          BarChartGroupData(
                            x: 1,
                            barRods: [
                              BarChartRodData(
                                toY: _totalPagado,
                                color: Colors.green,
                                width: 40,
                                borderRadius: const BorderRadius.only(
                                  topLeft: Radius.circular(6),
                                  topRight: Radius.circular(6),
                                ),
                              ),
                            ],
                          ),
                          BarChartGroupData(
                            x: 2,
                            barRods: [
                              BarChartRodData(
                                toY: _totalGastos,
                                color: Colors.red,
                                width: 40,
                                borderRadius: const BorderRadius.only(
                                  topLeft: Radius.circular(6),
                                  topRight: Radius.circular(6),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _buildSummaryCard(String title, double value, Color color, IconData icon) {
    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: 32),
            const SizedBox(height: 8),
            Text(
              title,
              style: const TextStyle(fontSize: 12),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 4),
            Text(
              '${value.toStringAsFixed(2)}€',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
