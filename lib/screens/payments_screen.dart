import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../providers/team_provider.dart';
import '../providers/auth_provider.dart';
import '../services/firestore_service.dart';
import '../models/models.dart';
import '../widgets/common_widgets.dart';
import '../utils/error_handler.dart';
import '../utils/logger.dart';
import 'fines_screen.dart';

class PaymentsScreen extends StatefulWidget {
  const PaymentsScreen({super.key});

  @override
  State<PaymentsScreen> createState() => _PaymentsScreenState();
}

class _PaymentsScreenState extends State<PaymentsScreen> {
  final FirestoreService _firestoreService = FirestoreService();
  String? _filterJugador;
  String? _filterJugadorId;

  @override
  void initState() {
    super.initState();
    // Auto-filtrar por jugador actual si no es admin
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final teamProvider = Provider.of<TeamProvider>(context, listen: false);
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      
      if (!teamProvider.isAdmin && authProvider.user != null) {
        final userId = authProvider.user!.uid;
        final userName = authProvider.userProfile?.nombreCompleto ?? 'Usuario';
        
        setState(() {
          _filterJugadorId = userId;
          _filterJugador = userName;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final teamProvider = Provider.of<TeamProvider>(context);

    if (teamProvider.currentTeam == null) {
      return const Scaffold(
        body: Center(child: Text('No hay equipo seleccionado')),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Pagos'),
        actions: [
          // Filtro por jugador
          IconButton(
            icon: const Icon(Icons.person_search),
            tooltip: 'Filtrar por jugador',
            onPressed: () => _showPlayerFilterDialog(context, teamProvider),
          ),
        ],
      ),
      body: StreamBuilder<List<Payment>>(
        stream: _firestoreService.getTeamPayments(teamProvider.currentTeam!.id),
        builder: (context, snapshot) {
          // Manejar estados de conexión
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const LoadingWidget();
          }

          if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          }

          // Verificar si hay datos (incluso si está vacío)
          if (!snapshot.hasData) {
            return const LoadingWidget();
          }

          var payments = snapshot.data!;
          
          // Filtrar por jugador si hay filtro activo (por ID para evitar confusiones)
          if (_filterJugadorId != null) {
            payments = payments.where((payment) => payment.jugadorId == _filterJugadorId).toList();
          }
          
          // Calcular estadísticas del jugador filtrado
          double totalPagado = 0;
          if (_filterJugador != null && payments.isNotEmpty) {
            for (var payment in payments) {
              totalPagado += payment.montoPagado;
            }
          }

          if (payments.isEmpty) {
            return EmptyWidget(
              message: _filterJugador != null 
                ? 'No hay pagos para $_filterJugador'
                : 'No hay pagos registrados',
              icon: Icons.payment,
            );
          }

          return Column(
            children: [
              // Mostrar estadísticas si hay filtro de jugador
              if (_filterJugador != null)
                Container(
                  margin: const EdgeInsets.all(16),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.green.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),

                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            _filterJugador!,
                            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close),
                            onPressed: () {
                              setState(() {
                                _filterJugador = null;
                              _filterJugadorId = null;
                                _filterJugadorId = null;

                              });
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Column(
                        children: [
                          Text(
                            'Total Pagado',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          Text(
                            '€${totalPagado.toStringAsFixed(2)}',
                            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: Colors.green,
                            ),
                          ),
                          Text(
                            '${payments.length} pago${payments.length != 1 ? 's' : ''}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: payments.length,
                  itemBuilder: (context, index) {
                    final payment = payments[index];
                    return CustomCard(
                      child: Row(
                        children: [
                          Expanded(
                            child: InkWell(
                              onTap: () {
                                // Navegar al detalle de la multa
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => FineDetailScreen(fineId: payment.fineId),
                                  ),
                                );
                              },
                              child: Row(
                                children: [
                                  Container(
                                    width: 50,
                                    height: 50,
                                    decoration: BoxDecoration(
                                      color: Colors.green.withValues(alpha: 0.1),
                                      borderRadius: BorderRadius.circular(8),
                                    ),

                                    child: const Icon(Icons.check_circle, color: Colors.green),
                                  ),
                                  const SizedBox(width: 16),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          payment.jugadorName,
                                          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                                fontWeight: FontWeight.bold,
                                              ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          DateFormat('dd/MM/yyyy HH:mm').format(payment.fechaPago),
                                          style: Theme.of(context).textTheme.bodySmall,
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    '€${payment.montoPagado.toStringAsFixed(2)}',
                                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                                          fontWeight: FontWeight.bold,
                                          color: Colors.green,
                                        ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          if (teamProvider.isAdmin) ...[
                            const SizedBox(width: 4),
                            IconButton(
                              icon: const Icon(Icons.delete, color: Colors.red),
                              tooltip: 'Eliminar pago',
                              onPressed: () => _showDeletePaymentDialog(context, payment),
                            ),
                          ],
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
      floatingActionButton: teamProvider.isAdmin
          ? FloatingActionButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const RegisterPaymentScreen()),
              ),
              child: const Icon(Icons.add),
            )
          : null,
    );
  }
  
  void _showPlayerFilterDialog(BuildContext context, TeamProvider teamProvider) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Filtrar por Jugador'),
        content: StreamBuilder<List<TeamMember>>(
          stream: _firestoreService.getTeamMembers(teamProvider.currentTeam!.id),
          builder: (context, memberSnapshot) {
            if (memberSnapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            
            final members = memberSnapshot.data ?? [];
            
            return StreamBuilder<List<TempPlayer>>(
              stream: _firestoreService.getTempPlayers(teamProvider.currentTeam!.id),
              builder: (context, tempSnapshot) {
                final tempPlayers = tempSnapshot.data ?? [];
                
                return SizedBox(
                  width: double.maxFinite,
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      ListTile(
                        title: const Text('Todos los jugadores'),
                        leading: const Icon(Icons.clear_all),
                        onTap: () {
                          setState(() {
                            _filterJugador = null;
                          });
                          Navigator.of(context).pop();
                        },
                      ),
                      const Divider(),
                      if (members.isNotEmpty) ...[
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                          child: Text(
                            'REGISTRADOS',
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: Colors.grey,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        ...members.map((member) => ListTile(
                          title: Text(member.userName),
                          leading: const Icon(Icons.person, color: Colors.blue),
                          onTap: () {
                            setState(() {
                              _filterJugador = member.userName;
                              _filterJugadorId = member.userId;
                            });
                            Navigator.of(context).pop();
                          },
                        )),
                      ],
                    ],
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }

  void _showDeletePaymentDialog(BuildContext context, Payment payment) async {
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('⚠️ Eliminar Pago'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '¿Estás seguro de eliminar este pago?',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.grey.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),

              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Jugador: ${payment.jugadorName}'),
                  Text('Monto: €${payment.montoPagado.toStringAsFixed(2)}'),
                  Text('Fecha: ${DateFormat('dd/MM/yyyy HH:mm').format(payment.fechaPago)}'),
                ],
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              '⚠️ Esto revertirá el pago:',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: Colors.orange,
              ),
            ),
            const SizedBox(height: 8),
            const Text('• El monto se devolverá a la multa'),
            const Text('• La multa volverá a estado pendiente o parcial'),
            const Text('• El registro del pago se eliminará'),
            const SizedBox(height: 16),
            const Text(
              'Esta acción NO se puede deshacer.',
              style: TextStyle(
                color: Colors.red,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );

    if (shouldDelete == true && context.mounted) {
      try {
        final authProvider = Provider.of<AuthProvider>(context, listen: false);
        await _firestoreService.deletePayment(
          payment.id,
          userId: authProvider.user!.uid,
          userName: authProvider.userProfile?.nombreCompleto ?? authProvider.user!.email ?? 'Admin',
        );

        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Pago eliminado y multa revertida'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Error al eliminar pago: ${e.toString()}'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }
}

class RegisterPaymentScreen extends StatefulWidget {
  const RegisterPaymentScreen({super.key});

  @override
  State<RegisterPaymentScreen> createState() => _RegisterPaymentScreenState();
}

class _RegisterPaymentScreenState extends State<RegisterPaymentScreen> {
  final _formKey = GlobalKey<FormState>();
  final _montoController = TextEditingController();
  final FirestoreService _firestoreService = FirestoreService();
  
  String? _selectedJugadorId;
  String? _selectedTempPlayerId;
  String? _selectedFineId;
  bool _isLoading = false;
  List<Fine> _playerFines = [];

  @override
  void dispose() {
    _montoController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final teamProvider = Provider.of<TeamProvider>(context);
    final authProvider = Provider.of<AuthProvider>(context); // Keep this, it is used for registradoPor


    return Scaffold(
      appBar: AppBar(
        title: const Text('Registrar Pago'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Seleccionar Jugador',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
              const SizedBox(height: 8),
              // Jugadores Registrados
              StreamBuilder<List<TeamMember>>(
                stream: _firestoreService.getTeamMembers(teamProvider.currentTeam!.id),
                builder: (context, memberSnapshot) {
                  if (memberSnapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  
                  final members = memberSnapshot.data ?? [];
                  
                  // Jugadores Temporales
                  return StreamBuilder<List<TempPlayer>>(
                    stream: _firestoreService.getTempPlayers(teamProvider.currentTeam!.id),
                    builder: (context, tempSnapshot) {
                      if (tempSnapshot.connectionState == ConnectionState.waiting) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      
                      final tempPlayers = tempSnapshot.data ?? [];
                      
                      // Determinar el valor seleccionado - VERIFICAR QUE EXISTE EN LAS LISTAS
                      String? currentValue;
                      if (_selectedJugadorId != null) {
                        // Verificar que el jugador existe en la lista
                        if (members.any((m) => m.userId == _selectedJugadorId)) {
                          currentValue = 'registered_$_selectedJugadorId';
                        } else {
                          // Si no existe, limpiar selección
                          _selectedJugadorId = null;
                        }
                      } else if (_selectedTempPlayerId != null) {
                        // Verificar que el jugador temporal existe en la lista
                        if (tempPlayers.any((tp) => tp.id == _selectedTempPlayerId)) {
                          currentValue = 'temp_$_selectedTempPlayerId';
                        } else {
                          // Si no existe, limpiar selección
                          _selectedTempPlayerId = null;
                        }
                      }
                      
                      return DropdownButtonFormField<String>(
                        value: currentValue,
                        decoration: const InputDecoration(
                          border: OutlineInputBorder(),
                          hintText: 'Selecciona un jugador',
                        ),
                        items: [
                          // Jugadores registrados
                          ...members.map((member) {
                            return DropdownMenuItem(
                              value: 'registered_${member.userId}',
                              child: Row(
                                children: [
                                  const Icon(Icons.person, size: 20, color: Colors.blue),
                                  const SizedBox(width: 8),
                                  Text(member.userName),
                                ],
                              ),
                            );
                          }),
                          // Jugadores temporales
                          ...tempPlayers.map((tempPlayer) {
                            return DropdownMenuItem(
                              value: 'temp_${tempPlayer.id}',
                              child: Row(
                                children: [
                                  const Icon(Icons.person_outline, size: 20, color: Colors.orange),
                                  const SizedBox(width: 8),
                                  Text('${tempPlayer.nombreCompleto} (temporal)'),
                                ],
                              ),
                            );
                          }),
                        ],
                        onChanged: (value) async {
                          if (value != null && value.startsWith('registered_')) {
                            final userId = value.substring('registered_'.length);
                            setState(() {
                              _selectedJugadorId = userId;
                              _selectedTempPlayerId = null;
                              _selectedFineId = null;
                            });
                            
                            final fines = await _firestoreService
                                .getPlayerFines(teamProvider.currentTeam!.id, userId)
                                .first;
                            setState(() {
                              _playerFines = fines.where((f) => !f.isPagada).toList();
                            });
                          } else if (value != null && value.startsWith('temp_')) {
                            final tempId = value.substring('temp_'.length);
                            setState(() {
                              _selectedTempPlayerId = tempId;
                              _selectedJugadorId = null;
                              _selectedFineId = null;
                            });
                            
                            // Obtener multas del jugador temporal
                            final allFines = await _firestoreService
                                .getTeamFines(teamProvider.currentTeam!.id)
                                .first;
                            setState(() {
                              _playerFines = allFines
                                  .where((f) => f.tempPlayerId == tempId && !f.isPagada)
                                  .toList();
                            });
                          }
                        },
                        validator: (value) {
                          if (value == null) return 'Selecciona un jugador';
                          return null;
                        },
                      );
                    },
                  );
                },
              ),
              const SizedBox(height: 16),
              
              if (_selectedJugadorId != null || _selectedTempPlayerId != null) ...[
                Text(
                  'Seleccionar Multa',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: _selectedFineId,
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                    hintText: 'Selecciona una multa',
                  ),
                  items: _playerFines.map((fine) {
                    return DropdownMenuItem(
                      value: fine.id,
                      child: Text(
                        '${fine.sancionName.isEmpty ? "Multa manual" : fine.sancionName} - Pendiente: €${fine.montoPendiente.toStringAsFixed(2)}',
                      ),
                    );
                  }).toList(),
                  onChanged: (value) {
                    setState(() {
                      _selectedFineId = value;
                      if (value != null) {
                        try {
                          final fine = _playerFines.firstWhere(
                            (f) => f.id == value,
                            orElse: () => throw Exception('Multa no encontrada'),
                          );
                          _montoController.text = fine.montoPendiente.toString();
                        } catch (e) {
                          Logger.error('Error al consultar multa', error: e, tag: 'TRANSACTION');
                          ErrorHandler.handleError(context, e, customMessage: 'Error al cargar datos de la multa');
                        }
                      }
                    });
                  },
                  validator: (value) {
                    if (value == null) return 'Selecciona una multa';
                    return null;
                  },
                ),
                const SizedBox(height: 16),
              ],
              
              CustomTextField(
                label: 'Monto a Pagar',
                controller: _montoController,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Ingresa un monto';
                  }
                  final monto = double.tryParse(value);
                  if (monto == null || monto <= 0) {
                    return 'Ingresa un monto válido';
                  }
                  if (_selectedFineId != null) {
                    final fine = _playerFines.firstWhere(
                      (f) => f.id == _selectedFineId,
                      orElse: () => throw Exception('Multa no encontrada'),
                    );
                    if (monto > fine.montoPendiente) {
                      return 'El monto no puede ser mayor al pendiente';
                    }
                  }
                  return null;
                },
              ),
              const SizedBox(height: 24),
              
              CustomButton(
                text: 'Registrar Pago',
                onPressed: _registerPayment,
                isLoading: _isLoading,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _registerPayment() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      final teamProvider = Provider.of<TeamProvider>(context, listen: false);
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      
      String jugadorId;
      String jugadorName;
      
      // Determinar si es jugador registrado o temporal
      if (_selectedJugadorId != null) {
        // Jugador registrado
        final members = await _firestoreService
            .getTeamMembers(teamProvider.currentTeam!.id)
            .first;
        
        final selectedMember = members.firstWhere(
          (m) => m.userId == _selectedJugadorId,
          orElse: () => throw Exception('Jugador no encontrado'),
        );
        jugadorId = selectedMember.userId;
        jugadorName = selectedMember.userName;
      } else if (_selectedTempPlayerId != null) {
        // Jugador temporal
        final tempPlayers = await _firestoreService
            .getTempPlayers(teamProvider.currentTeam!.id)
            .first;
        
        final selectedTempPlayer = tempPlayers.firstWhere(
          (tp) => tp.id == _selectedTempPlayerId,
          orElse: () => throw Exception('Jugador temporal no encontrado'),
        );
        jugadorId = selectedTempPlayer.id;
        jugadorName = selectedTempPlayer.nombreCompleto;
      } else {
        throw Exception('No se seleccionó ningún jugador');
      }

      await _firestoreService.registerPayment(
        fineId: _selectedFineId!,
        teamId: teamProvider.currentTeam!.id,
        jugadorId: jugadorId,
        montoPagado: double.parse(_montoController.text),
        registradoPor: authProvider.user!.uid,
        jugadorName: jugadorName,
        registradoPorNombre: authProvider.userProfile?.nombreCompleto ?? authProvider.user!.email ?? 'Admin',
      );

      if (mounted) {
        Navigator.of(context).pop();
        ErrorHandler.showSuccessSnackbar(context, 'Pago registrado exitosamente');
      }
    } catch (e) {
      Logger.error('Error registrando pago', error: e, tag: 'TRANSACTION');
      if (mounted) {
        ErrorHandler.handleError(context, e, customMessage: 'Error al registrar el pago');
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }
}
