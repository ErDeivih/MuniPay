import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/team_provider.dart';
import '../services/firestore_service.dart';
import '../models/models.dart';
import '../widgets/common_widgets.dart';
import '../utils/error_handler.dart';
import '../utils/logger.dart';

class SanctionCatalogScreen extends StatelessWidget {
  const SanctionCatalogScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final teamProvider = Provider.of<TeamProvider>(context);
    final firestoreService = FirestoreService();

    if (teamProvider.currentTeam == null) {
      return const Scaffold(
        body: Center(child: Text('No hay equipo seleccionado')),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Catálogo de Sanciones'),
      ),
      body: StreamBuilder<List<Sanction>>(
        stream: firestoreService.getTeamSanctions(teamProvider.currentTeam!.id),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const LoadingWidget();
          }

          if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          }

          final sanctions = snapshot.data ?? [];

          if (sanctions.isEmpty) {
            return const EmptyWidget(
              message: 'No hay sanciones registradas',
              icon: Icons.list_alt,
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: sanctions.length,
            itemBuilder: (context, index) {
              final sanction = sanctions[index];
              return CustomCard(
                onTap: teamProvider.isAdmin 
                    ? () => _showEditSanctionDialog(context, sanction)
                    : null, // No permitir tap si no es admin
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            sanction.nombre,
                            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            sanction.tieneMultiplicador
                                ? sanction.formatoCompleto
                                : '€${sanction.monto.toStringAsFixed(2)}',
                            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                                  color: Theme.of(context).primaryColor,
                                  fontWeight: FontWeight.bold,
                                ),
                          ),
                          if (sanction.descripcionIncremento != null &&
                              sanction.descripcionIncremento!.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              sanction.descripcionIncremento!,
                              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: Colors.grey,
                                  ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (teamProvider.isAdmin)
                      IconButton(
                        icon: const Icon(Icons.delete, color: Colors.red),
                        onPressed: () => _showDeleteConfirmation(context, sanction),
                      ),
                  ],
                ),
              );
            },
          );
        },
      ),
      floatingActionButton: teamProvider.isAdmin
          ? FloatingActionButton(
              onPressed: () => _showCreateSanctionDialog(context),
              child: const Icon(Icons.add),
            )
          : null, // No mostrar botón si no es admin
    );
  }

  void _showCreateSanctionDialog(BuildContext context) {
    final nombreController = TextEditingController();
    final montoController = TextEditingController();
    final descripcionController = TextEditingController();
    final unidadController = TextEditingController();
    final valorMultController = TextEditingController();
    final formKey = GlobalKey<FormState>();
    bool tieneMultiplicador = false;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('Nueva Sanción'),
          content: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CustomTextField(
                    label: 'Nombre',
                    controller: nombreController,
                    validator: (value) {
                      if (value == null || value.isEmpty) return 'Requerido';
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  CustomTextField(
                    label: tieneMultiplicador ? 'Monto Base' : 'Monto',
                    controller: montoController,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    validator: (value) {
                      if (value == null || value.isEmpty) return 'Requerido';
                      if (double.tryParse(value) == null) return 'Número inválido';
                      return null;
                    },
                  ),
                  const SizedBox(height: 8),
                  CheckboxListTile(
                    title: const Text('Tiene cantidad variable'),
                    subtitle: const Text('Ej: multa por minutos tarde, prendas olvidadas'),
                    value: tieneMultiplicador,
                    onChanged: (value) => setState(() => tieneMultiplicador = value ?? false),
                    contentPadding: EdgeInsets.zero,
                  ),
                  if (tieneMultiplicador) ...[
                    const SizedBox(height: 8),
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
                          const Text(
                            'Configuración del Multiplicador',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: 12),
                          CustomTextField(
                            label: 'Unidad (ej: minutos, prendas, faltas)',
                            controller: unidadController,
                            validator: (value) {
                              if (tieneMultiplicador && (value == null || value.isEmpty)) {
                                return 'Requerido';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 12),
                          CustomTextField(
                            label: 'Costo por unidad (ej: 0.10)',
                            controller: valorMultController,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            validator: (value) {
                              if (tieneMultiplicador) {
                                if (value == null || value.isEmpty) return 'Requerido';
                                if (double.tryParse(value) == null) return 'Número inválido';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 8),
                          if (montoController.text.isNotEmpty && valorMultController.text.isNotEmpty)
                            Text(
                              'Ejemplo: €${montoController.text} + 10 ${unidadController.text} × €${valorMultController.text} = €${(double.tryParse(montoController.text) ?? 0) + (10 * (double.tryParse(valorMultController.text) ?? 0))}',
                              style: TextStyle(
                                fontSize: 11,
                                color: Colors.grey[600],
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  CustomTextField(
                    label: 'Descripción (opcional)',
                    controller: descripcionController,
                    maxLines: 2,
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancelar'),
            ),
            TextButton(
              onPressed: () async {
                if (formKey.currentState!.validate()) {
                  final teamProvider = Provider.of<TeamProvider>(context, listen: false);
                  final firestoreService = FirestoreService();

                  try {
                    await firestoreService.createSanction(
                      teamId: teamProvider.currentTeam!.id,
                      nombre: nombreController.text.trim(),
                      monto: double.parse(montoController.text),
                      descripcionIncremento: descripcionController.text.trim().isEmpty
                          ? null
                          : descripcionController.text.trim(),
                      tieneMultiplicador: tieneMultiplicador,
                      unidadMultiplicador: tieneMultiplicador ? unidadController.text.trim() : null,
                      valorMultiplicador: tieneMultiplicador ? double.parse(valorMultController.text) : null,
                    );

                    if (context.mounted) {
                      Navigator.of(context).pop();
                      ErrorHandler.showSuccessSnackbar(context, 'Sanción creada');
                    }
                  } catch (e) {
                    Logger.error('Error creando sanción', error: e, tag: 'TEAM');
                    if (context.mounted) {
                      ErrorHandler.handleError(context, e, customMessage: 'Error al crear la sanción');
                    }
                  }
                }
              },
              child: const Text('Crear'),
            ),
          ],
        ),
      ),
    );
  }

  void _showEditSanctionDialog(BuildContext context, Sanction sanction) {
    final nombreController = TextEditingController(text: sanction.nombre);
    final montoController = TextEditingController(text: sanction.monto.toString());
    final descripcionController = TextEditingController(text: sanction.descripcionIncremento ?? '');
    final unidadController = TextEditingController(text: sanction.unidadMultiplicador ?? '');
    final valorMultController = TextEditingController(text: sanction.valorMultiplicador?.toString() ?? '');
    final formKey = GlobalKey<FormState>();
    bool tieneMultiplicador = sanction.tieneMultiplicador;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('Editar Sanción'),
          content: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CustomTextField(
                    label: 'Nombre',
                    controller: nombreController,
                    validator: (value) {
                      if (value == null || value.isEmpty) return 'Requerido';
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  CustomTextField(
                    label: tieneMultiplicador ? 'Monto Base' : 'Monto',
                    controller: montoController,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    validator: (value) {
                      if (value == null || value.isEmpty) return 'Requerido';
                      if (double.tryParse(value) == null) return 'Número inválido';
                      return null;
                    },
                  ),
                  const SizedBox(height: 8),
                  CheckboxListTile(
                    title: const Text('Tiene cantidad variable'),
                    subtitle: const Text('Ej: multa por minutos tarde, prendas olvidadas'),
                    value: tieneMultiplicador,
                    onChanged: (value) => setState(() => tieneMultiplicador = value ?? false),
                    contentPadding: EdgeInsets.zero,
                  ),
                  if (tieneMultiplicador) ...[
                    const SizedBox(height: 8),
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
                          const Text(
                            'Configuración del Multiplicador',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: 12),
                          CustomTextField(
                            label: 'Unidad (ej: minutos, prendas, faltas)',
                            controller: unidadController,
                            validator: (value) {
                              if (tieneMultiplicador && (value == null || value.isEmpty)) {
                                return 'Requerido';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 12),
                          CustomTextField(
                            label: 'Costo por unidad (ej: 0.10)',
                            controller: valorMultController,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            validator: (value) {
                              if (tieneMultiplicador) {
                                if (value == null || value.isEmpty) return 'Requerido';
                                if (double.tryParse(value) == null) return 'Número inválido';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 8),
                          if (montoController.text.isNotEmpty && valorMultController.text.isNotEmpty)
                            Text(
                              'Ejemplo: €${montoController.text} + 10 ${unidadController.text} × €${valorMultController.text} = €${(double.tryParse(montoController.text) ?? 0) + (10 * (double.tryParse(valorMultController.text) ?? 0))}',
                              style: TextStyle(
                                fontSize: 11,
                                color: Colors.grey[600],
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  CustomTextField(
                    label: 'Descripción (opcional)',
                    controller: descripcionController,
                    maxLines: 2,
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancelar'),
            ),
            TextButton(
              onPressed: () async {
                if (formKey.currentState!.validate()) {
                  final firestoreService = FirestoreService();

                  try {
                    await firestoreService.updateSanction(
                      sanctionId: sanction.id,
                      nombre: nombreController.text.trim(),
                      monto: double.parse(montoController.text),
                      descripcionIncremento: descripcionController.text.trim().isEmpty
                          ? null
                          : descripcionController.text.trim(),
                      tieneMultiplicador: tieneMultiplicador,
                      unidadMultiplicador: tieneMultiplicador ? unidadController.text.trim() : null,
                      valorMultiplicador: tieneMultiplicador ? double.parse(valorMultController.text) : null,
                    );

                    if (context.mounted) {
                      Navigator.of(context).pop();
                      ErrorHandler.showSuccessSnackbar(context, 'Sanción actualizada');
                    }
                  } catch (e) {
                    Logger.error('Error actualizando sanción', error: e, tag: 'TEAM');
                    if (context.mounted) {
                      ErrorHandler.handleError(context, e, customMessage: 'Error al actualizar la sanción');
                    }
                  }
                }
              },
              child: const Text('Guardar'),
            ),
          ],
        ),
      ),
    );
  }

  void _showDeleteConfirmation(BuildContext context, Sanction sanction) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Eliminar Sanción'),
        content: Text('¿Estás seguro de eliminar "${sanction.nombre}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () async {
              final firestoreService = FirestoreService();
              try {
                await firestoreService.deleteSanction(sanction.id);
                if (context.mounted) {
                  Navigator.of(context).pop();
                  ErrorHandler.showSuccessSnackbar(context, 'Sanción eliminada');
                }
              } catch (e) {
                Logger.error('Error eliminando sanción', error: e, tag: 'TEAM');
                if (context.mounted) {
                  ErrorHandler.handleError(context, e, customMessage: 'Error al eliminar la sanción');
                }
              }
            },
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
  }
}
