import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../providers/auth_provider.dart';
import '../providers/team_provider.dart';
import '../services/firestore_service.dart';
import '../utils/logger.dart';
import 'package:intl/intl.dart';

class ExpensesScreen extends StatefulWidget {
  const ExpensesScreen({super.key});

  @override
  State<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends State<ExpensesScreen> {
  final FirestoreService _firestoreService = FirestoreService();
  final _conceptoController = TextEditingController();
  final _descripcionController = TextEditingController();
  final _montoController = TextEditingController();

  @override
  void dispose() {
    _conceptoController.dispose();
    _descripcionController.dispose();
    _montoController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final teamProvider = Provider.of<TeamProvider>(context);
    final authProvider = Provider.of<AuthProvider>(context);
    final currentTeam = teamProvider.currentTeam;
    final isAdmin = teamProvider.userRole == 'admin';

    if (currentTeam == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Gastos del Equipo')),
        body: const Center(child: Text('No hay equipo seleccionado')),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Gastos del Equipo'),
      ),
      body: Column(
        children: [
          // Estadísticas financieras
          FutureBuilder<Map<String, double>>(
            future: _firestoreService.getTeamFinancialStats(currentTeam.id),
            builder: (context, snapshot) {
              if (!snapshot.hasData) {
                return const Padding(
                  padding: EdgeInsets.all(16.0),
                  child: CircularProgressIndicator(),
                );
              }

              final stats = snapshot.data!;
              final recaudado = stats['recaudado'] ?? 0;
              final gastado = stats['gastado'] ?? 0;
              final disponible = stats['disponible'] ?? 0;

              return Container(
                margin: const EdgeInsets.all(16),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _buildStatColumn('Recaudado', recaudado, Colors.green),
                        _buildStatColumn('Gastado', gastado, Colors.orange),
                        _buildStatColumn('Disponible', disponible, 
                          disponible >= 0 ? Colors.blue : Colors.red),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),

          // Lista de gastos
          Expanded(
            child: StreamBuilder<List<TeamExpense>>(
              stream: _firestoreService.getTeamExpenses(currentTeam.id),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  Logger.error('Error cargando gastos', error: snapshot.error, tag: 'EXPENSES');
                  return Center(child: Text('Error: ${snapshot.error}'));
                }

                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }

                final expenses = snapshot.data!;

                if (expenses.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.shopping_cart_outlined, 
                          size: 64, 
                          color: Colors.grey[400]),
                        const SizedBox(height: 16),
                        Text(
                          'No hay gastos registrados',
                          style: TextStyle(
                            fontSize: 18,
                            color: Colors.grey[600],
                          ),
                        ),
                        if (isAdmin) ...[
                          const SizedBox(height: 8),
                          Text(
                            'Toca el + para añadir el primer gasto',
                            style: TextStyle(color: Colors.grey[500]),
                          ),
                        ],
                      ],
                    ),
                  );
                }

                return ListView.builder(
                  itemCount: expenses.length,
                  padding: const EdgeInsets.all(8),
                  itemBuilder: (context, index) {
                    final expense = expenses[index];
                    return Card(
                      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      child: ListTile(
                        onTap: isAdmin ? () => _showEditExpenseDialog(context, expense, teamProvider) : null,
                        leading: CircleAvatar(
                          backgroundColor: Colors.orange[100],
                          child: Icon(
                            _getExpenseIcon(expense.concepto),
                            color: Colors.orange[700],
                          ),
                        ),
                        title: Text(
                          expense.concepto,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (expense.descripcion != null && expense.descripcion!.isNotEmpty)
                              Text(expense.descripcion!),
                            const SizedBox(height: 4),
                            Text(
                              '${DateFormat('dd/MM/yyyy').format(expense.fecha)} - ${expense.registradoPorNombre}',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey[600],
                              ),
                            ),
                          ],
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '-${expense.monto.toStringAsFixed(2)}€',
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: Colors.red,
                              ),
                            ),
                            if (isAdmin) ...[
                              const SizedBox(width: 8),
                              IconButton(
                                icon: const Icon(Icons.edit, color: Colors.blue),
                                onPressed: () => _showEditExpenseDialog(context, expense, teamProvider),
                                tooltip: 'Editar',
                              ),
                              IconButton(
                                icon: const Icon(Icons.delete, color: Colors.red),
                                onPressed: () => _confirmDeleteExpense(context, expense, teamProvider),
                                tooltip: 'Eliminar',
                              ),
                            ],
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: isAdmin
          ? FloatingActionButton(
              onPressed: () => _showAddExpenseDialog(context, currentTeam.id, authProvider, teamProvider),
              child: const Icon(Icons.add),
              tooltip: 'Añadir gasto',
            )
          : null,
    );
  }

  Widget _buildStatColumn(String label, double value, Color color) {
    return Column(
      children: [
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
          '${value.toStringAsFixed(2)}€',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
      ],
    );
  }

  IconData _getExpenseIcon(String concepto) {
    final conceptoLower = concepto.toLowerCase();
    if (conceptoLower.contains('balon') || conceptoLower.contains('balón')) {
      return Icons.sports_soccer;
    } else if (conceptoLower.contains('cena') || conceptoLower.contains('comida')) {
      return Icons.restaurant;
    } else if (conceptoLower.contains('material') || conceptoLower.contains('equip')) {
      return Icons.sports;
    } else if (conceptoLower.contains('transport')) {
      return Icons.directions_bus;
    } else if (conceptoLower.contains('bebida')) {
      return Icons.local_bar;
    }
    return Icons.shopping_bag;
  }

  void _showAddExpenseDialog(BuildContext context, String teamId, AuthProvider authProvider, TeamProvider teamProvider) {
    _conceptoController.clear();
    _descripcionController.clear();
    _montoController.clear();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Registrar Gasto'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: _conceptoController,
                decoration: const InputDecoration(
                  labelText: 'Concepto *',
                  hintText: 'Ej: Balones, Cena equipo, Material',
                ),
                textCapitalization: TextCapitalization.words,
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _montoController,
                decoration: const InputDecoration(
                  labelText: 'Monto *',
                  suffixText: '€',
                ),
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _descripcionController,
                decoration: const InputDecoration(
                  labelText: 'Descripción (opcional)',
                  hintText: 'Detalles del gasto',
                ),
                maxLines: 3,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => _createExpense(context, teamId, authProvider, teamProvider),
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
  }

  Future<void> _createExpense(
    BuildContext context,
    String teamId,
    AuthProvider authProvider,
    TeamProvider teamProvider,
  ) async {
    final concepto = _conceptoController.text.trim();
    final montoText = _montoController.text.trim();
    final descripcion = _descripcionController.text.trim();

    if (concepto.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('El concepto es obligatorio')),
      );
      return;
    }

    if (montoText.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('El monto es obligatorio')),
      );
      return;
    }

    final monto = double.tryParse(montoText);
    if (monto == null || monto <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('El monto debe ser mayor a 0')),
      );
      return;
    }

    try {
      await _firestoreService.createExpense(
        teamId: teamId,
        monto: monto,
        concepto: concepto,
        descripcion: descripcion.isEmpty ? null : descripcion,
        registradoPor: authProvider.user!.uid,
        registradoPorNombre: authProvider.userProfile?.nombreCompleto ?? 'Unknown',
      );

      if (!context.mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gasto registrado: $concepto - ${monto.toStringAsFixed(2)}€')),
      );
      
      // Refrescar estadísticas en home y esta pantalla
      teamProvider.notifyListeners();
      setState(() {});
    } catch (e) {
      Logger.error('Error creando gasto', error: e, tag: 'EXPENSES');
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
    }
  }

  void _showEditExpenseDialog(BuildContext context, TeamExpense expense, TeamProvider teamProvider) {
    _conceptoController.text = expense.concepto;
    _descripcionController.text = expense.descripcion ?? '';
    _montoController.text = expense.monto.toString();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Editar Gasto'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: _conceptoController,
                decoration: const InputDecoration(
                  labelText: 'Concepto *',
                  hintText: 'Ej: Balones, Cena equipo, Material',
                ),
                textCapitalization: TextCapitalization.words,
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _montoController,
                decoration: const InputDecoration(
                  labelText: 'Monto *',
                  suffixText: '€',
                ),
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _descripcionController,
                decoration: const InputDecoration(
                  labelText: 'Descripción (opcional)',
                  hintText: 'Detalles del gasto',
                ),
                maxLines: 3,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => _updateExpense(context, expense, teamProvider),
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
  }

  Future<void> _updateExpense(
    BuildContext context,
    TeamExpense expense,
    TeamProvider teamProvider,
  ) async {
    final concepto = _conceptoController.text.trim();
    final montoText = _montoController.text.trim();
    final descripcion = _descripcionController.text.trim();

    if (concepto.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('El concepto es obligatorio')),
      );
      return;
    }

    if (montoText.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('El monto es obligatorio')),
      );
      return;
    }

    final monto = double.tryParse(montoText);
    if (monto == null || monto <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('El monto debe ser mayor a 0')),
      );
      return;
    }

    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final teamProvider = Provider.of<TeamProvider>(context, listen: false);
      await _firestoreService.updateExpense(
        expenseId: expense.id,
        teamId: teamProvider.currentTeam!.id,
        monto: monto,
        concepto: concepto,
        descripcion: descripcion.isEmpty ? null : descripcion,
        userId: authProvider.user?.uid,
        userName: authProvider.userProfile?.nombreCompleto,
      );

      if (!context.mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gasto actualizado: $concepto - ${monto.toStringAsFixed(2)}€')),
      );
      
      // Refrescar estadísticas en home y esta pantalla
      teamProvider.notifyListeners();
      setState(() {});
    } catch (e) {
      Logger.error('Error actualizando gasto', error: e, tag: 'EXPENSES');
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
    }
  }

  void _confirmDeleteExpense(BuildContext context, TeamExpense expense, TeamProvider teamProvider) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Eliminar Gasto'),
        content: Text('¿Eliminar el gasto "${expense.concepto}" de ${expense.monto.toStringAsFixed(2)}€?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () async {
              try {
                final authProvider = Provider.of<AuthProvider>(context, listen: false);
                await _firestoreService.deleteExpense(
                  expense.id,
                  userId: authProvider.user?.uid,
                  userName: authProvider.userProfile?.nombreCompleto,
                  teamId: expense.teamId,
                );
                if (!context.mounted) return;
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Gasto eliminado')),
                );
                
                // Refrescar estadísticas en home y esta pantalla
                teamProvider.notifyListeners();
                setState(() {});
              } catch (e) {
                Logger.error('Error eliminando gasto', error: e, tag: 'EXPENSES');
                if (!context.mounted) return;
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Error: $e')),
                );
              }
            },
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
  }
}
