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

class FinesScreen extends StatefulWidget {
  const FinesScreen({super.key});

  @override
  State<FinesScreen> createState() => _FinesScreenState();
}

class _FinesScreenState extends State<FinesScreen> {
  final FirestoreService _firestoreService = FirestoreService();
  String? _filterEstado;
  String? _filterJugador;
  String? _filterJugadorId;
  String? _filterTempPlayerId;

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
          _filterTempPlayerId = null;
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
        title: const Text('Multas'),
        actions: [
          // Filtro por estado
          PopupMenuButton<String>(
            icon: const Icon(Icons.filter_alt),
            tooltip: 'Filtrar por estado',
            onSelected: (value) {
              setState(() {
                _filterEstado = value == 'todas' ? null : value;
              });
            },
            itemBuilder: (context) => [
              const PopupMenuItem(value: 'todas', child: Text('Todas')),
              const PopupMenuItem(value: 'pendiente', child: Text('Pendientes')),
              const PopupMenuItem(value: 'parcial', child: Text('Parciales')),
              const PopupMenuItem(value: 'pagada', child: Text('Pagadas')),
            ],
          ),
          // Filtro por jugador
          IconButton(
            icon: const Icon(Icons.person_search),
            tooltip: 'Filtrar por jugador',
            onPressed: () => _showPlayerFilterDialog(context),
          ),
        ],
      ),
      body: StreamBuilder<List<Fine>>(
        stream: _firestoreService.getTeamFines(
          teamProvider.currentTeam!.id,
          estado: _filterEstado,
        ),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const LoadingWidget();
          }

          if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          }

          var fines = snapshot.data ?? [];
          
          // Filtrar por jugador si hay filtro activo (por ID para evitar confusiones)
          if (_filterJugadorId != null || _filterTempPlayerId != null) {
            fines = fines.where((fine) {
              if (_filterJugadorId != null) {
                return fine.jugadorId == _filterJugadorId;
              } else {
                return fine.tempPlayerId == _filterTempPlayerId;
              }
            }).toList();
          }
          
          // Calcular estadísticas del jugador filtrado
          double totalMonto = 0;
          double totalPagado = 0;
          if (_filterJugador != null && fines.isNotEmpty) {
            for (var fine in fines) {
              totalMonto += fine.monto;
              totalPagado += fine.montoPagado;
            }
          }

          if (fines.isEmpty) {
            return EmptyWidget(
              message: _filterJugador != null 
                ? 'No hay multas para $_filterJugador'
                : 'No hay multas registradas',
              icon: Icons.receipt_long,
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
                    color: Theme.of(context).primaryColor.withValues(alpha: 0.1),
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
                              _filterTempPlayerId = null;
                              });
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          Column(
                            children: [
                              Text(
                                'Total',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                              Text(
                                '${totalMonto.toStringAsFixed(2)}€',
                                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                                  fontWeight: FontWeight.bold,
                                  color: Colors.red,
                                ),
                              ),
                            ],
                          ),
                          Column(
                            children: [
                              Text(
                                'Pagado',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                              Text(
                                '${totalPagado.toStringAsFixed(2)}€',
                                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                                  fontWeight: FontWeight.bold,
                                  color: Colors.green,
                                ),
                              ),
                            ],
                          ),
                          Column(
                            children: [
                              Text(
                                'Pendiente',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                              Text(
                                '${(totalMonto - totalPagado).toStringAsFixed(2)}€',
                                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                                  fontWeight: FontWeight.bold,
                                  color: Colors.orange,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: fines.length,
                  itemBuilder: (context, index) {
                    final fine = fines[index];
              return CustomCard(
                child: Row(
                  children: [
                    Expanded(
                      child: InkWell(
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
                                Expanded(
                                  child: Text(
                                    fine.jugadorName.isEmpty ? 'Jugador desconocido' : fine.jugadorName,
                                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                          fontWeight: FontWeight.bold,
                                        ),
                                  ),
                                ),
                                _EstadoChip(estado: fine.estado),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              fine.sancionName.isEmpty ? 'Multa manual' : fine.sancionName,
                              style: Theme.of(context).textTheme.bodyLarge,
                            ),
                            const SizedBox(height: 8),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('Monto: ${fine.monto.toStringAsFixed(2)}€'),
                                    Text('Pagado: ${fine.montoPagado.toStringAsFixed(2)}€'),
                                    Text(
                                      'Pendiente: ${fine.montoPendiente.toStringAsFixed(2)}€',
                                      style: const TextStyle(fontWeight: FontWeight.bold),
                                    ),
                                  ],
                                ),
                                Text(
                                  DateFormat('dd/MM/yyyy').format(fine.createdAt),
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (teamProvider.isAdmin) ...[
                      const SizedBox(width: 8),
                      IconButton(
                        icon: const Icon(Icons.delete, color: Colors.red),
                        tooltip: 'Eliminar multa',
                        onPressed: () => _showDeleteFineDialog(context, fine),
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
                MaterialPageRoute(builder: (_) => const NewFineScreen()),
              ),
              child: const Icon(Icons.add),
            )
          : null,
    );
  }

  void _showDeleteFineDialog(BuildContext context, Fine fine) async {
    final hasPagos = fine.montoPagado > 0;
    
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('⚠️ Eliminar Multa'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '¿Estás seguro de eliminar esta multa?',
              style: TextStyle(fontWeight: FontWeight.bold),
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
                  Text('Jugador: ${fine.jugadorName}'),
                  Text('Sanción: ${fine.sancionName.isEmpty ? 'Multa manual' : fine.sancionName}'),
                  Text('Monto: ${fine.monto.toStringAsFixed(2)}€'),
                  if (hasPagos) ...[
                    const SizedBox(height: 4),
                    Text(
                      'Pagado: ${fine.montoPagado.toStringAsFixed(2)}€',
                      style: const TextStyle(
                        color: Colors.orange,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (hasPagos) ...[
              const SizedBox(height: 16),
              const Text(
                '⚠️ Esta multa tiene pagos registrados:',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Colors.orange,
                ),
              ),
              const SizedBox(height: 8),
              const Text('• Los pagos asociados también serán eliminados'),
              const Text('• Se perderá el historial de pagos'),
            ],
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
        await _firestoreService.deleteFine(
          fine.id,
          userId: authProvider.user?.uid,
          userName: authProvider.userProfile?.nombreCompleto,
        );

        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Multa eliminada exitosamente'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Error al eliminar multa: ${e.toString()}'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }
  
  void _showPlayerFilterDialog(BuildContext context) {
    final teamProvider = Provider.of<TeamProvider>(context, listen: false);
    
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
                            _filterJugadorId = null;
                            _filterTempPlayerId = null;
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
                              _filterTempPlayerId = null;
                            });
                            Navigator.of(context).pop();
                          },
                        )),
                      ],
                      if (tempPlayers.isNotEmpty) ...[
                        const Divider(),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                          child: Text(
                            'TEMPORALES',
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: Colors.grey,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        ...tempPlayers.map((tempPlayer) => ListTile(
                          title: Text(tempPlayer.nombreCompleto),
                          subtitle: const Text('Jugador temporal'),
                          leading: const Icon(Icons.person_outline, color: Colors.orange),
                          onTap: () {
                            setState(() {
                              _filterJugador = tempPlayer.nombreCompleto;
                              _filterJugadorId = null;
                              _filterTempPlayerId = tempPlayer.id;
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
}

class FineDetailScreen extends StatelessWidget {
  final String fineId;
  final FirestoreService _firestoreService = FirestoreService();

  FineDetailScreen({super.key, required this.fineId});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Detalle de Multa'),
      ),
      body: FutureBuilder<Fine?>(
        future: _getFine(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const LoadingWidget();
          }

          if (snapshot.hasError || snapshot.data == null) {
            return const Center(child: Text('Error al cargar la multa'));
          }

          final fine = snapshot.data!;

          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Información',
                              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                                    fontWeight: FontWeight.bold,
                                  ),
                            ),
                            _EstadoChip(estado: fine.estado),
                          ],
                        ),
                        const Divider(height: 24),
                        _InfoRow('Jugador:', fine.jugadorName),
                        _InfoRow(
                          'Sanción:',
                          fine.sancionName.isEmpty ? 'Multa manual' : fine.sancionName,
                        ),
                        _InfoRow('Monto Total:', '${fine.monto.toStringAsFixed(2)}€'),
                        _InfoRow('Monto Pagado:', '${fine.montoPagado.toStringAsFixed(2)}€'),
                        _InfoRow(
                          'Monto Pendiente:',
                          '${fine.montoPendiente.toStringAsFixed(2)}€',
                          valueStyle: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 18,
                          ),
                        ),
                        _InfoRow(
                          'Fecha:',
                          DateFormat('dd/MM/yyyy HH:mm').format(fine.createdAt),
                        ),
                        if (fine.notas != null && fine.notas!.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          Text(
                            'Notas:',
                            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                          ),
                          const SizedBox(height: 4),
                          Text(fine.notas!),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Historial de Pagos',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
                const SizedBox(height: 8),
                StreamBuilder<List<Payment>>(
                  stream: _firestoreService.getFinePayments(fineId),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const LoadingWidget();
                    }

                    final payments = snapshot.data ?? [];

                    if (payments.isEmpty) {
                      return const Card(
                        child: Padding(
                          padding: EdgeInsets.all(32),
                          child: Center(
                            child: Text('No hay pagos registrados'),
                          ),
                        ),
                      );
                    }

                    return ListView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: payments.length,
                      itemBuilder: (context, index) {
                        final payment = payments[index];
                        return CustomCard(
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${payment.montoPagado.toStringAsFixed(2)}€',
                                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                          fontWeight: FontWeight.bold,
                                        ),
                                  ),
                                  Text(
                                    DateFormat('dd/MM/yyyy HH:mm').format(payment.fechaPago),
                                    style: Theme.of(context).textTheme.bodySmall,
                                  ),
                                ],
                              ),
                              const Icon(Icons.check_circle, color: Colors.green),
                            ],
                          ),
                        );
                      },
                    );
                  },
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<Fine?> _getFine() async {
    try {
      final doc = await _firestoreService.db.collection('fines').doc(fineId).get();
      if (doc.exists) {
        return Fine.fromFirestore(doc);
      }
      return null;
    } catch (e) {
      return null;
    }
  }
}

class NewFineScreen extends StatefulWidget {
  const NewFineScreen({super.key});

  @override
  State<NewFineScreen> createState() => _NewFineScreenState();
}

class _NewFineScreenState extends State<NewFineScreen> {
  final _formKey = GlobalKey<FormState>();
  final _montoController = TextEditingController();
  final _notasController = TextEditingController();
  final _cantidadMultController = TextEditingController();
  final FirestoreService _firestoreService = FirestoreService();
  
  String? _selectedJugadorId;
  String? _selectedTempPlayerId;
  String? _selectedSancionId;
  Sanction? _selectedSanction;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    // Listener para actualizar el UI cuando cambie la cantidad
    _cantidadMultController.addListener(() {
      if (_selectedSanction?.tieneMultiplicador == true) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _montoController.dispose();
    _notasController.dispose();
    _cantidadMultController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final teamProvider = Provider.of<TeamProvider>(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Nueva Multa'),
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
                  final members = memberSnapshot.data ?? [];
                  
                  // Jugadores Temporales
                  return StreamBuilder<List<TempPlayer>>(
                    stream: _firestoreService.getTempPlayers(teamProvider.currentTeam!.id),
                    builder: (context, tempSnapshot) {
                      final tempPlayers = tempSnapshot.data ?? [];
                      
                      // Determinar el valor seleccionado
                      String? currentValue;
                      if (_selectedJugadorId != null) {
                        currentValue = 'registered_$_selectedJugadorId';
                      } else if (_selectedTempPlayerId != null) {
                        currentValue = 'temp_$_selectedTempPlayerId';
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
                        onChanged: (value) {
                          setState(() {
                            if (value != null && value.startsWith('registered_')) {
                              _selectedJugadorId = value.substring('registered_'.length);
                              _selectedTempPlayerId = null;
                            } else if (value != null && value.startsWith('temp_')) {
                              _selectedTempPlayerId = value.substring('temp_'.length);
                              _selectedJugadorId = null;
                            }
                          });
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
              
              Text(
                'Seleccionar Sanción (opcional)',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
              const SizedBox(height: 8),
              StreamBuilder<List<Sanction>>(
                stream: _firestoreService.getTeamSanctions(teamProvider.currentTeam!.id),
                builder: (context, snapshot) {
                  final sanctions = snapshot.data ?? [];
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      DropdownButtonFormField<String>(
                        value: _selectedSancionId,
                        decoration: const InputDecoration(
                          border: OutlineInputBorder(),
                          hintText: 'Multa manual o selecciona sanción',
                        ),
                        items: [
                          const DropdownMenuItem(
                            value: null,
                            child: Text('Multa manual'),
                          ),
                          ...sanctions.map((sanction) {
                            return DropdownMenuItem(
                              value: sanction.id,
                              child: Text(
                                '${sanction.nombre} (${sanction.tieneMultiplicador ? sanction.formatoCompleto : "${sanction.monto}€"})'
                              ),
                            );
                          }),
                        ],
                        onChanged: (value) {
                          setState(() {
                            _selectedSancionId = value;
                            if (value != null) {
                              try {
                                _selectedSanction = sanctions.firstWhere(
                                  (s) => s.id == value,
                                  orElse: () => throw Exception('Sanción no encontrada'),
                                );
                                _montoController.text = _selectedSanction!.monto.toString();
                                if (!_selectedSanction!.tieneMultiplicador) {
                                  _cantidadMultController.clear();
                                }
                              } catch (e) {
                                Logger.error('Error al consultar sanción', error: e, tag: 'TEAM');
                                ErrorHandler.handleError(context, e, customMessage: 'Error al cargar datos de la sanción');
                              }
                            } else {
                              _selectedSanction = null;
                            }
                          });
                        },
                      ),
                      if (_selectedSanction?.tieneMultiplicador == true) ...[
                        const SizedBox(height: 16),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.blue.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.blue.withValues(alpha: 0.3)),
                            ),
                            child: Column(

                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Icon(Icons.calculate, size: 20, color: Colors.blue),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Cantidad Variable',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: Colors.blue[700],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              CustomTextField(
                                label: 'Cantidad de ${_selectedSanction!.unidadMultiplicador}',
                                controller: _cantidadMultController,
                                keyboardType: TextInputType.number,
                                validator: (value) {
                                  if (_selectedSanction?.tieneMultiplicador == true) {
                                    if (value == null || value.isEmpty) {
                                      return 'Requerido';
                                    }
                                    if (double.tryParse(value) == null) {
                                      return 'Número inválido';
                                    }
                                  }
                                  return null;
                                },
                              ),
                              if (_cantidadMultController.text.isNotEmpty &&
                                  double.tryParse(_cantidadMultController.text) != null) ...[
                                const SizedBox(height: 12),
                                  Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      color: Colors.green.withValues(alpha: 0.1),
                                      borderRadius: BorderRadius.circular(4),
                                    ),

                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Expanded(
                                        child: Text(
                                          'Cálculo: ${_selectedSanction!.monto.toStringAsFixed(2)}€ + ${_cantidadMultController.text} ${_selectedSanction!.unidadMultiplicador} × ${_selectedSanction!.valorMultiplicador!.toStringAsFixed(2)}€',
                                          style: const TextStyle(fontSize: 12),
                                        ),
                                      ),
                                      Text(
                                        '= ${(_selectedSanction!.monto + (double.parse(_cantidadMultController.text) * _selectedSanction!.valorMultiplicador!)).toStringAsFixed(2)}€',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14,
                                          color: Colors.green,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ],
                  );
                },
              ),
              const SizedBox(height: 16),
              
              CustomTextField(
                label: 'Monto',
                controller: _montoController,
                keyboardType: TextInputType.number,
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Ingresa un monto';
                  }
                  if (double.tryParse(value) == null) {
                    return 'Ingresa un número válido';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              
              CustomTextField(
                label: 'Notas (opcional)',
                controller: _notasController,
                maxLines: 3,
              ),
              const SizedBox(height: 24),
              
              CustomButton(
                text: 'Crear Multa',
                onPressed: _createFine,
                isLoading: _isLoading,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _createFine() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      final teamProvider = Provider.of<TeamProvider>(context, listen: false);
      
      String? jugadorId;
      String? tempPlayerId;
      String jugadorName = '';
      
      // Determinar si es jugador registrado o temporal
      if (_selectedJugadorId != null) {
        final members = await _firestoreService
            .getTeamMembers(teamProvider.currentTeam!.id)
            .first;
        final selectedMember = members.firstWhere(
          (m) => m.userId == _selectedJugadorId,
          orElse: () => throw Exception('Jugador no encontrado'),
        );
        jugadorId = _selectedJugadorId;
        jugadorName = selectedMember.userName;
      } else if (_selectedTempPlayerId != null) {
        final tempPlayers = await _firestoreService
            .getTempPlayers(teamProvider.currentTeam!.id)
            .first;
        final selectedTemp = tempPlayers.firstWhere(
          (t) => t.id == _selectedTempPlayerId,
          orElse: () => throw Exception('Jugador temporal no encontrado'),
        );
        tempPlayerId = _selectedTempPlayerId;
        jugadorName = selectedTemp.nombreCompleto;
      }
      
      String sancionName = 'Multa manual';
      double? cantidadMult;
      String? detalleCalculo;
      double montoFinal = double.parse(_montoController.text);
      
      if (_selectedSanction != null) {
        sancionName = _selectedSanction!.nombre;
        
        // Calcular monto con multiplicador si corresponde
        if (_selectedSanction!.tieneMultiplicador && 
            _cantidadMultController.text.isNotEmpty) {
          cantidadMult = double.parse(_cantidadMultController.text);
          double montoBase = _selectedSanction!.monto;
          double montoMultiplicador = cantidadMult * _selectedSanction!.valorMultiplicador!;
          montoFinal = montoBase + montoMultiplicador;
          
          detalleCalculo = 'Base: ${montoBase.toStringAsFixed(2)}€ + '
              '${cantidadMult.toStringAsFixed(0)} ${_selectedSanction!.unidadMultiplicador} × '
              '${_selectedSanction!.valorMultiplicador!.toStringAsFixed(2)}€ = '
              '${montoFinal.toStringAsFixed(2)}€';
        }
      }

      await _firestoreService.createFine(
        teamId: teamProvider.currentTeam!.id,
        jugadorId: jugadorId,
        tempPlayerId: tempPlayerId,
        sancionId: _selectedSancionId,
        monto: montoFinal,
        notas: _notasController.text.isEmpty ? null : _notasController.text,
        creadoPor: 'admin',
        jugadorName: jugadorName,
        sancionName: sancionName,
        cantidadMultiplicador: cantidadMult,
        detalleCalculo: detalleCalculo,
        creadoPorNombre: Provider.of<AuthProvider>(context, listen: false).userProfile?.nombreCompleto,
      );

      if (mounted) {
        Navigator.of(context).pop();
        ErrorHandler.showSuccessSnackbar(context, 'Multa creada exitosamente');
      }
    } catch (e) {
      Logger.error('Error creando multa', error: e, tag: 'TRANSACTION');
      if (mounted) {
        ErrorHandler.handleError(context, e, customMessage: 'Error al crear la multa');
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }
}

class _EstadoChip extends StatelessWidget {
  final String estado;

  const _EstadoChip({required this.estado});

  @override
  Widget build(BuildContext context) {
    Color color;
    switch (estado) {
      case 'pendiente':
        color = Colors.red;
        break;
      case 'parcial':
        color = Colors.orange;
        break;
      case 'pagada':
        color = Colors.green;
        break;
      default:
        color = Colors.grey;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(

        estado.toUpperCase(),
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;
  final TextStyle? valueStyle;

  const _InfoRow(this.label, this.value, {this.valueStyle});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Colors.grey[600],
                ),
          ),
          Text(
            value,
            style: valueStyle ?? Theme.of(context).textTheme.bodyLarge,
          ),
        ],
      ),
    );
  }
}
