import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../providers/auth_provider.dart';
import '../providers/team_provider.dart';
import '../services/firestore_service.dart';
import '../models/models.dart';
import '../widgets/common_widgets.dart';
import '../widgets/team_photo_avatar.dart';
import '../utils/logger.dart';
import 'fines_screen.dart';
import 'payments_screen.dart';
import 'settings_screen.dart';
import 'sanctions_screen.dart';
import 'members_screen.dart';
import 'expenses_screen.dart';
import 'statistics/statistics_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedIndex = 0;

  final List<Widget> _screens = [
    const DashboardScreen(),
    const FinesScreen(),
    const PaymentsScreen(),
    const SettingsScreen(),
  ];

  @override
  void initState() {
    super.initState();
    // Notificar cambios y iniciar listener DESPUÉS de navegar
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final teamProvider = Provider.of<TeamProvider>(context, listen: false);
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      
      // Recargar el rol del usuario para asegurar que está actualizado
      // (soluciona el problema de "olvidar" que eres admin al reabrir la app)
      if (teamProvider.currentTeam != null && authProvider.user != null) {
        await teamProvider.loadUserRole(authProvider.user!.uid, notify: true);
        Logger.debug('Rol recargado en HomeScreen: ${teamProvider.isAdmin ? "Admin" : "Jugador"}', 'HOME');
      }
      
      teamProvider.listenToTeamMembers();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _screens[_selectedIndex],
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        onTap: (index) => setState(() => _selectedIndex = index),
        type: BottomNavigationBarType.fixed,
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.home),
            label: 'Inicio',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.receipt),
            label: 'Multas',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.payment),
            label: 'Pagos',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.settings),
            label: 'Ajustes',
          ),
        ],
      ),
    );
  }
}

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final teamProvider = Provider.of<TeamProvider>(context);
    final authProvider = Provider.of<AuthProvider>(context);

    if (teamProvider.currentTeam == null) {
      return const Scaffold(
        body: Center(child: Text('No hay equipo seleccionado')),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            TeamPhotoAvatar(
              photoUrl: teamProvider.currentTeam!.photoUrl,
              radius: 18,
              defaultIcon: Icons.groups,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                teamProvider.currentTeam!.nombre,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.info_outline),
            onPressed: () => _showTeamInfo(context, teamProvider.currentTeam!),
          ),
        ],
      ),
      body: teamProvider.isAdmin
          ? AdminDashboard(
              teamId: teamProvider.currentTeam!.id,
              userId: authProvider.user!.uid,
            )
          : PlayerDashboard(
              teamId: teamProvider.currentTeam!.id,
              userId: authProvider.user!.uid,
            ),
    );
  }

  void _showTeamInfo(BuildContext context, Team team) {
    final teamProvider = Provider.of<TeamProvider>(context, listen: false);
    final firestoreService = FirestoreService();
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Información del Equipo'),
        content: StreamBuilder<List<TempPlayer>>(
          stream: firestoreService.getTempPlayers(team.id),
          builder: (context, snapshot) {
            final tempPlayers = snapshot.data ?? [];
            final admins = teamProvider.teamMembers.where((m) => m.rol == 'admin').length;
            final jugadores = teamProvider.teamMembers.where((m) => m.rol != 'admin').length;
            final totalPlayers = jugadores + tempPlayers.length;
            
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Nombre: ${team.nombre}'),
                const SizedBox(height: 8),
                Text('Código: ${team.invitationCode ?? "N/A"}'),
                const SizedBox(height: 8),
                Text('Creado: ${DateFormat('dd/MM/yyyy').format(team.createdAt)}'),
                const SizedBox(height: 8),
                const Divider(),
                const SizedBox(height: 8),
                Text('Total jugadores: $totalPlayers'),
                const SizedBox(height: 4),
                Text('  • Registrados: $jugadores'),
                const SizedBox(height: 4),
                Text('  • Temporales: ${tempPlayers.length}'),
                const SizedBox(height: 8),
                Text('Administradores: $admins'),
              ],
            );
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cerrar'),
          ),
        ],
      ),
    );
  }
}

class AdminDashboard extends StatelessWidget {
  final String teamId;
  final String userId;
  final FirestoreService _firestoreService = FirestoreService();

  AdminDashboard({super.key, required this.teamId, required this.userId});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, double>>(
      future: _firestoreService.getTeamStats(teamId),
      builder: (context, teamSnapshot) {
        if (teamSnapshot.connectionState == ConnectionState.waiting) {
          return const LoadingWidget();
        }

        final teamStats = teamSnapshot.data ?? {};
        final totalDeudaEquipo = teamStats['totalDeuda'] ?? 0;
        final totalPagadoEquipo = teamStats['totalPagado'] ?? 0;
        final totalPendienteEquipo = teamStats['totalPendiente'] ?? 0;

        return FutureBuilder<Map<String, double>>(
          future: _firestoreService.getTeamFinancialStats(teamId),
          builder: (context, financialSnapshot) {
            final financialStats = financialSnapshot.data ?? {};
            final totalRecaudado = financialStats['recaudado'] ?? 0;
            final totalGastado = financialStats['gastado'] ?? 0;
            final disponible = financialStats['disponible'] ?? 0;

            return FutureBuilder<Map<String, double>>(
              future: _firestoreService.getPlayerStats(teamId, userId),
              builder: (context, playerSnapshot) {
                final playerStats = playerSnapshot.data ?? {};
                final miDeuda = playerStats['totalDeuda'] ?? 0;
                final miPagado = playerStats['totalPagado'] ?? 0;
                final miPendiente = playerStats['totalPendiente'] ?? 0;

                return SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '💰 Finanzas del Equipo',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                  const SizedBox(height: 16),
                  
                  // 2x2 estructura compacta
                  Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: _StatCard(
                              title: 'Recaudado',
                              value: '${totalRecaudado.toStringAsFixed(2)}€',
                              icon: Icons.monetization_on,
                              color: Colors.green,
                              isSecondary: true,
                              showIcon: false,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _StatCard(
                              title: 'Deuda',
                              value: '${totalPendienteEquipo.toStringAsFixed(2)}€',
                              icon: Icons.pending_actions,
                              color: Colors.red,
                              isSecondary: true,
                              showIcon: false,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: _StatCard(
                              title: 'Gastado',
                              value: '${totalGastado.toStringAsFixed(2)}€',
                              icon: Icons.shopping_cart,
                              color: Colors.orange,
                              isSecondary: true,
                              showIcon: false,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _StatCard(
                              title: 'Disponible',
                              value: '${disponible.toStringAsFixed(2)}€',
                              icon: Icons.account_balance,
                              color: disponible >= 0 ? Colors.blue : Colors.red,
                              isSecondary: true,
                              showIcon: false,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  
                  const SizedBox(height: 16),
                  
                  // Botones en fila horizontal
                  Builder(
                    builder: (context) {
                      final teamProvider = Provider.of<TeamProvider>(context);
                      final canSeeCharts = teamProvider.isAdmin || (teamProvider.currentTeam?.jugadoresVerGraficas ?? false);
                      
                      return Row(
                        children: [
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: () => Navigator.of(context).push(
                                MaterialPageRoute(builder: (_) => const ExpensesScreen()),
                              ),
                              icon: const Icon(Icons.receipt_long),
                              label: const Text('Ver Gastos'),
                              style: ElevatedButton.styleFrom(
                                padding: const EdgeInsets.all(16),
                                backgroundColor: Colors.blue,
                                foregroundColor: Colors.white,
                              ),
                            ),
                          ),
                          if (canSeeCharts) const SizedBox(width: 12),
                          if (canSeeCharts)
                            Expanded(
                              child: ElevatedButton.icon(
                                onPressed: () => Navigator.of(context).push(
                                  MaterialPageRoute(builder: (_) => const StatisticsScreen()),
                                ),
                                icon: const Icon(Icons.bar_chart),
                                label: const Text('Gráficas'),
                                style: ElevatedButton.styleFrom(
                                  padding: const EdgeInsets.all(16),
                                  backgroundColor: Colors.teal,
                                  foregroundColor: Colors.white,
                                ),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                  
                  const SizedBox(height: 20),
                  const Divider(),
                  const SizedBox(height: 20),
                  
                  Text(
                    '👤 Mis Finanzas',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                  const SizedBox(height: 16),
                  
                  Row(
                    children: [
                      Expanded(
                        child: _StatCard(
                          title: 'Mi Pendiente',
                          value: '${miPendiente.toStringAsFixed(2)}€',
                          icon: Icons.warning_amber,
                          color: miPendiente > 0 ? Colors.orange : Colors.grey,
                          isSecondary: true,
                          showIcon: false,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _StatCard(
                          title: 'Mi Pagado',
                          value: '${miPagado.toStringAsFixed(2)}€',
                          icon: Icons.check_circle_outline,
                          color: Colors.grey,
                          isSecondary: true,
                          showIcon: false,
                        ),
                      ),
                    ],
                  ),
                  
                  const SizedBox(height: 20),
                  const Divider(),
                  const SizedBox(height: 16),
                  
                  Row(
                    children: [
                      Expanded(
                        child: _QuickActionCard(
                          title: 'Nueva Multa',
                          icon: Icons.add_circle,
                          color: Colors.blue,
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(builder: (_) => const NewFineScreen()),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _QuickActionCard(
                          title: 'Registrar Pago',
                          icon: Icons.payment,
                          color: Colors.green,
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(builder: (_) => const RegisterPaymentScreen()),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _QuickActionCard(
                          title: 'Sanciones',
                          icon: Icons.list,
                          color: Colors.purple,
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(builder: (_) => const SanctionCatalogScreen()),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _QuickActionCard(
                          title: 'Miembros',
                          icon: Icons.people,
                          color: Colors.teal,
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(builder: (_) => const TeamMembersScreen()),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
              },
            );
          },
        );
      },
    );
  }
}

class PlayerDashboard extends StatefulWidget {
  final String teamId;
  final String userId;

  const PlayerDashboard({super.key, required this.teamId, required this.userId});

  @override
  State<PlayerDashboard> createState() => _PlayerDashboardState();
}

class _PlayerDashboardState extends State<PlayerDashboard> {
  final FirestoreService _firestoreService = FirestoreService();
  late Future<List<Map<String, double>>> _statsFuture;

  @override
  void initState() {
    super.initState();
    _loadStats();
  }

  void _loadStats() {
    _statsFuture = Future.wait([
      _firestoreService.getTeamStats(widget.teamId),
      _firestoreService.getTeamFinancialStats(widget.teamId),
      _firestoreService.getPlayerStats(widget.teamId, widget.userId),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Map<String, double>>>(
      future: _statsFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const LoadingWidget();
        }

        final teamStats = snapshot.data?[0] ?? {};
        final financeStats = snapshot.data?[1] ?? {};
        final playerStats = snapshot.data?[2] ?? {};
        
        final totalDeudaEquipo = teamStats['totalDeuda'] ?? 0;
        final totalPagadoEquipo = teamStats['totalPagado'] ?? 0;
        final totalPendienteEquipo = teamStats['totalPendiente'] ?? 0;
        
        final recaudado = financeStats['recaudado'] ?? 0;
        final gastado = financeStats['gastado'] ?? 0;
        final disponible = financeStats['disponible'] ?? 0;
        
        final miDeuda = playerStats['totalDeuda'] ?? 0;
        final miPagado = playerStats['totalPagado'] ?? 0;
        final miPendiente = playerStats['totalPendiente'] ?? 0;

        return SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '💰 Finanzas del Equipo',
                        style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                      ),
                      const SizedBox(height: 16),
                      
                      // 2x2 estructura compacta
                      Column(
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: _StatCard(
                                  title: 'Recaudado',
                                  value: '${recaudado.toStringAsFixed(2)}€',
                                  icon: Icons.monetization_on,
                                  color: Colors.green,
                                  isSecondary: true,
                                  showIcon: false,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _StatCard(
                                  title: 'Deuda',
                                  value: '${totalPendienteEquipo.toStringAsFixed(2)}€',
                                  icon: Icons.pending_actions,
                                  color: Colors.red,
                                  isSecondary: true,
                                  showIcon: false,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: _StatCard(
                                  title: 'Gastado',
                                  value: '${gastado.toStringAsFixed(2)}€',
                                  icon: Icons.shopping_cart,
                                  color: Colors.orange,
                                  isSecondary: true,
                                  showIcon: false,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _StatCard(
                                  title: 'Disponible',
                                  value: '${disponible.toStringAsFixed(2)}€',
                                  icon: Icons.account_balance,
                                  color: disponible >= 0 ? Colors.blue : Colors.red,
                                  isSecondary: true,
                                  showIcon: false,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      
                      const SizedBox(height: 16),
                      
                      // Botones en fila horizontal
                      Builder(
                        builder: (context) {
                          final teamProvider = Provider.of<TeamProvider>(context);
                          final canSeeCharts = teamProvider.isAdmin || (teamProvider.currentTeam?.jugadoresVerGraficas ?? false);
                          
                          return Row(
                            children: [
                              Expanded(
                                child: ElevatedButton.icon(
                                  onPressed: () => Navigator.of(context).push(
                                    MaterialPageRoute(builder: (_) => const ExpensesScreen()),
                                  ),
                                  icon: const Icon(Icons.receipt_long),
                                  label: const Text('Ver Gastos'),
                                  style: ElevatedButton.styleFrom(
                                    padding: const EdgeInsets.all(16),
                                    backgroundColor: Colors.blue,
                                    foregroundColor: Colors.white,
                                  ),
                                ),
                              ),
                              if (canSeeCharts) const SizedBox(width: 12),
                              if (canSeeCharts)
                                Expanded(
                                  child: ElevatedButton.icon(
                                    onPressed: () => Navigator.of(context).push(
                                      MaterialPageRoute(builder: (_) => const StatisticsScreen()),
                                    ),
                                    icon: const Icon(Icons.bar_chart),
                                    label: const Text('Gráficas'),
                                    style: ElevatedButton.styleFrom(
                                      padding: const EdgeInsets.all(16),
                                      backgroundColor: Colors.teal,
                                      foregroundColor: Colors.white,
                                    ),
                                  ),
                                ),
                            ],
                          );
                        },
                      ),
                      
                      const SizedBox(height: 20),
                      const Divider(),
                      const SizedBox(height: 20),
                      
                      Text(
                        '👤 Mis Finanzas',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                      ),
                      const SizedBox(height: 16),
                      
                      Row(
                        children: [
                          Expanded(
                            child: _StatCard(
                              title: 'Mi Pendiente',
                            value: '${miPendiente.toStringAsFixed(2)}€',
                              icon: Icons.warning_amber,
                              color: miPendiente > 0 ? Colors.orange : Colors.grey,
                              isSecondary: true,
                              showIcon: false,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _StatCard(
                              title: 'Mi Pagado',
                              value: '${miPagado.toStringAsFixed(2)}€',
                              icon: Icons.check_circle_outline,
                              color: Colors.grey,
                              isSecondary: true,
                              showIcon: false,
                            ),
                          ),
                        ],
                      ),
                  
                  const SizedBox(height: 24),
                  
                  Text(
                    'Mis Multas Pendientes',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                  const SizedBox(height: 16),
                  
                  StreamBuilder<List<Fine>>(
                    stream: _firestoreService.getPlayerFines(widget.teamId, widget.userId),
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const Center(
                          child: Padding(
                            padding: EdgeInsets.all(16.0),
                            child: CircularProgressIndicator(),
                          ),
                        );
                      }

                      if (snapshot.hasError) {
                        Logger.error('Error cargando multas del jugador', error: snapshot.error, tag: 'PLAYER_DASHBOARD');
                        return Center(
                          child: Text('Error: ${snapshot.error}'),
                        );
                      }

                      final allFines = snapshot.data ?? [];
                      final fines = allFines.where((f) => f.estado != 'pagada').toList();
                      
                      Logger.debug('Multas jugador - Total: ${allFines.length}, Pendientes: ${fines.length}', 'PLAYER_DASHBOARD');

                      if (fines.isEmpty) {
                        return const EmptyWidget(
                          message: '¡No tienes multas pendientes!',
                          icon: Icons.check_circle_outline,
                        );
                      }

                      return ListView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: fines.length,
                        itemBuilder: (context, index) {
                          final fine = fines[index];
                          return CustomCard(
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => FineDetailScreen(fineId: fine.id),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      fine.sancionName.isEmpty ? 'Multa manual' : fine.sancionName,
                                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                            fontWeight: FontWeight.bold,
                                          ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                      decoration: BoxDecoration(
                                      color: fine.estado == 'pendiente'
                                          ? Colors.red.withValues(alpha: 0.1)
                                          : Colors.orange.withValues(alpha: 0.1),
                                      borderRadius: BorderRadius.circular(4),
                                    ),

                                      child: Text(
                                        fine.estado.toUpperCase(),
                                        style: TextStyle(
                                          color: fine.estado == 'pendiente' ? Colors.red : Colors.orange,
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text('Monto: ${fine.monto.toStringAsFixed(2)}€'),
                                    Text('Pendiente: ${fine.montoPendiente.toStringAsFixed(2)}€'),
                                  ],
                                ),
                                if (fine.notas != null && fine.notas!.isNotEmpty) ...[
                                  const SizedBox(height: 8),
                                  Text(
                                    fine.notas!,
                                    style: Theme.of(context).textTheme.bodySmall,
                                  ),
                                ],
                              ],
                            ),
                          );
                        },
                      );
                    },
                  ),
                  
                  const SizedBox(height: 24),
                  
                  // Acciones rápidas para jugadores
                  Text(
                    'Acciones',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                  const SizedBox(height: 16),
                  
                  Row(
                    children: [
                      Expanded(
                        child: _QuickActionCard(
                          title: 'Catálogo de Sanciones',
                          icon: Icons.list,
                          color: Colors.purple,
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(builder: (_) => const SanctionCatalogScreen()),
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: _QuickActionCard(
                          title: 'Miembros',
                          icon: Icons.people,
                          color: Colors.blue,
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(builder: (_) => const TeamMembersScreen()),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
      },
    );
  }
}

class _StatCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;
  final bool isSecondary;
  final bool showIcon;

  const _StatCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
    this.isSecondary = false,
    this.showIcon = true,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: isSecondary ? 1 : 2,
      child: Padding(
        padding: EdgeInsets.all(showIcon ? 16 : 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (showIcon) ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Icon(
                    icon, 
                    color: color, 
                    size: isSecondary ? 24 : 32,
                  ),
                ],
              ),
              const SizedBox(height: 12),
            ],
            Text(
              title,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: isSecondary ? Colors.grey[600] : null,
                fontSize: isSecondary ? 12 : null,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              value,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: color,
                    fontSize: isSecondary ? 20 : null,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickActionCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _QuickActionCard({
    required this.title,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: color, size: 32),
              const SizedBox(height: 6),
              Text(
                title,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      fontSize: 11,
                    ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// Helper para mostrar estadísticas financieras
Widget _buildFinancialStat(BuildContext context, String label, String value, IconData icon, Color color) {
  return Column(
    children: [
      Icon(icon, color: color, size: 20),
      const SizedBox(height: 4),
      Text(
        label,
        style: TextStyle(
          fontSize: 12,
          color: Colors.grey[700],
          fontWeight: FontWeight.w500,
        ),
      ),
      const SizedBox(height: 4),
      Text(
        value,
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.bold,
          color: color,
        ),
      ),
    ],
  );
}

// Las clases NewFineScreen, RegisterPaymentScreen, etc. están definidas en sus respectivos archivos
