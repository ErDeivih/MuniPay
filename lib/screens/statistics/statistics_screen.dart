import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/team_provider.dart';
import 'charts/multas_por_jugador_chart.dart';
import 'charts/pagado_vs_pendiente_chart.dart';
import 'charts/distribucion_sanciones_chart.dart';
import 'charts/evolucion_multas_chart.dart';
import 'charts/balance_general_chart.dart';

class StatisticsScreen extends StatefulWidget {
  const StatisticsScreen({Key? key}) : super(key: key);

  @override
  State<StatisticsScreen> createState() => _StatisticsScreenState();
}

class _StatisticsScreenState extends State<StatisticsScreen> {
  @override
  Widget build(BuildContext context) {
    final teamProvider = Provider.of<TeamProvider>(context);
    final authProvider = Provider.of<AuthProvider>(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Estadísticas'),
        backgroundColor: Theme.of(context).primaryColor,
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header
            const Text(
              'Gráficas y Análisis',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              'Visualiza estadísticas del equipo',
              style: TextStyle(color: Colors.grey),
            ),
            const SizedBox(height: 24),

            // Grid de gráficas
            _buildChartButton(
              context,
              icon: Icons.bar_chart,
              title: 'Multas por Jugador',
              subtitle: 'Ver quién tiene más multas',
              color: Colors.blue,
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const MultasPorJugadorChart(),
                ),
              ),
            ),
            const SizedBox(height: 12),

            _buildChartButton(
              context,
              icon: Icons.compare_arrows,
              title: 'Pagado vs Pendiente',
              subtitle: 'Comparar lo pagado y lo que falta',
              color: Colors.green,
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const PagadoVsPendienteChart(),
                ),
              ),
            ),
            const SizedBox(height: 12),

            _buildChartButton(
              context,
              icon: Icons.pie_chart,
              title: 'Distribución de Sanciones',
              subtitle: 'Qué sanciones son más comunes',
              color: Colors.orange,
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const DistribucionSancionesChart(),
                ),
              ),
            ),
            const SizedBox(height: 12),

            _buildChartButton(
              context,
              icon: Icons.show_chart,
              title: 'Evolución en el Tiempo',
              subtitle: 'Cómo cambian las multas mes a mes',
              color: Colors.purple,
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const EvolucionMultasChart(),
                ),
              ),
            ),
            const SizedBox(height: 12),

            _buildChartButton(
              context,
              icon: Icons.account_balance_wallet,
              title: 'Balance General',
              subtitle: 'Resumen de ingresos y gastos',
              color: Colors.teal,
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const BalanceGeneralChart(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildChartButton(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Card(
      elevation: 2,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  color: color.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: color, size: 32),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Colors.grey,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.arrow_forward_ios, size: 16, color: Colors.grey),
            ],
          ),
        ),
      ),
    );
  }
}
