import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../providers/team_provider.dart';
import '../models/models.dart';
import '../widgets/common_widgets.dart';
import '../utils/logger.dart';
import '../utils/error_handler.dart';
import 'home_screen.dart';

class TeamSelectionScreen extends StatefulWidget {
  const TeamSelectionScreen({super.key});

  @override
  State<TeamSelectionScreen> createState() => _TeamSelectionScreenState();
}

class _TeamSelectionScreenState extends State<TeamSelectionScreen> {
  bool _isNavigating = false;

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final teamProvider = Provider.of<TeamProvider>(context);

    // Si debemos navegar al HomeScreen, hacerlo en el siguiente frame

    if (authProvider.user == null) {
      return const Scaffold(
        body: Center(child: Text('Usuario no autenticado')),
      );
    }


    return Scaffold(
      appBar: AppBar(
        title: const Text('Mis Equipos'),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () async {
              await authProvider.signOut();
              if (context.mounted) {
                Navigator.of(context).pushNamedAndRemoveUntil('/', (route) => false);
              }
            },
          ),
        ],
      ),
      body: StreamBuilder<List<Team>>(
        stream: teamProvider.getUserTeams(authProvider.user!.uid),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const LoadingWidget();
          }

          if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          }

          final teams = snapshot.data ?? [];

          if (teams.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const EmptyWidget(
                    message: 'No tienes equipos aún',
                    icon: Icons.group,
                  ),
                  const SizedBox(height: 24),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 32),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        CustomButton(
                          text: 'Crear Equipo',
                          onPressed: () => _showCreateTeamDialog(context),
                        ),
                        const SizedBox(height: 16),
                        CustomButton(
                          text: 'Unirse a Equipo',
                          onPressed: () => _showJoinTeamDialog(context),
                          isOutlined: true,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: teams.length,
            itemBuilder: (context, index) {
              final team = teams[index];
              return CustomCard(
                onTap: () => _selectTeam(context, team),
                child: Row(
                  children: [
                    Container(
                      width: 50,
                      height: 50,
                      decoration: BoxDecoration(
                        color: Theme.of(context).primaryColor.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),

                      child: Icon(
                        Icons.group,
                        color: Theme.of(context).primaryColor,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            team.nombre,
                            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Código: ${team.invitationCode ?? "N/A"}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right),
                  ],
                ),
              );
            },
          );
        },
      ),
      floatingActionButton: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          FloatingActionButton.extended(
            heroTag: 'join',
            onPressed: () => _showJoinTeamDialog(context),
            icon: const Icon(Icons.person_add),
            label: const Text('Unirse'),
          ),
          const SizedBox(height: 16),
          FloatingActionButton.extended(
            heroTag: 'create',
            onPressed: () => _showCreateTeamDialog(context),
            icon: const Icon(Icons.add),
            label: const Text('Crear'),
          ),
        ],
      ),
    );
  }

  Future<void> _selectTeam(BuildContext context, Team team) async {
    if (_isNavigating) {
      Logger.debug('⏸️ Navegación ya en progreso, ignorando', 'TEAM');
      return;
    }
    
    _isNavigating = true;
    Logger.team('🔵 INICIO _selectTeam: ${team.nombre} (ID: ${team.id})');
    
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final teamProvider = Provider.of<TeamProvider>(context, listen: false);

    try {
      Logger.debug('✓ Usuario ID: ${authProvider.user?.uid}', 'TEAM');
      
      // Establecer equipo y cargar rol SIN notificar (evita reconstrucción)
      teamProvider.setCurrentTeam(team, notify: false);
      
      if (!mounted) return;
      
      await teamProvider.loadUserRole(authProvider.user!.uid, notify: false);
      
      if (!mounted) return;

      Logger.team('✅ Equipo configurado, navegando...');

      // Navegar - el notifyListeners() se hace en HomeScreen.initState
      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const HomeScreen()),
        );
      }
    } catch (e) {
      _isNavigating = false;
      Logger.error('Error en _selectTeam', error: e, tag: 'TEAM');
      // NO usar ErrorHandler aquí porque el context puede estar desactivado
      debugPrint('Error seleccionando equipo: $e');
    }
  }

  void _showCreateTeamDialog(BuildContext context) async {
    if (!context.mounted) return;

    final nameController = TextEditingController();
    final formKey = GlobalKey<FormState>();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Crear Equipo'),
        content: Form(
          key: formKey,
          child: CustomTextField(
            label: 'Nombre del equipo',
            controller: nameController,
            validator: (value) {
              if (value == null || value.isEmpty) {
                return 'Ingresa un nombre';
              }
              return null;
            },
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
                final authProvider = Provider.of<AuthProvider>(context, listen: false);
                final teamProvider = Provider.of<TeamProvider>(context, listen: false);

                try {
                  // Validaciones de seguridad con logs
                  Logger.team('Iniciando creación de equipo');
                  Logger.debug('Usuario: ${authProvider.user?.uid}, Email: ${authProvider.user?.email}, Nombre: ${authProvider.userProfile?.nombreCompleto}', 'TEAM');

                  if (authProvider.user == null) {
                    throw Exception('Usuario no autenticado');
                  }

                  if (authProvider.user!.email == null) {
                    throw Exception('Email del usuario no disponible');
                  }

                  if (authProvider.userProfile == null) {
                    throw Exception('Perfil del usuario no cargado');
                  }

                  if (authProvider.userProfile!.nombreCompleto.isEmpty) {
                    throw Exception('Nombre completo del usuario no disponible');
                  }

                  await teamProvider.createTeam(
                    nombre: nameController.text.trim(),
                    userId: authProvider.user!.uid,
                    userName: authProvider.userProfile!.nombreCompleto,
                    userEmail: authProvider.user!.email!,
                  );

                  Logger.team('Equipo creado exitosamente');

                  if (context.mounted) {
                    Navigator.of(context).pop();
                    ErrorHandler.showSuccessSnackbar(
                      context,
                      'Equipo creado exitosamente',
                    );
                  }
                } catch (e) {
                  Logger.error('Error creando equipo', error: e, tag: 'TEAM');
                  
                  if (context.mounted) {
                    ErrorHandler.handleError(
                      context,
                      e,
                      customMessage: 'Error al crear equipo',
                    );
                  }
                }
              }
            },
            child: const Text('Crear'),
          ),
        ],
      ),
    );
  }

  void _showJoinTeamDialog(BuildContext context) {
    final codeController = TextEditingController();
    final formKey = GlobalKey<FormState>();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Unirse a Equipo'),
        content: Form(
          key: formKey,
          child: CustomTextField(
            label: 'Código de invitación',
            controller: codeController,
            validator: (value) {
              if (value == null || value.isEmpty) {
                return 'Ingresa un código';
              }
              return null;
            },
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
                final authProvider = Provider.of<AuthProvider>(context, listen: false);
                final teamProvider = Provider.of<TeamProvider>(context, listen: false);

                try {
                  await teamProvider.joinTeam(
                    code: codeController.text.trim().toUpperCase(),
                    userId: authProvider.user!.uid,
                    userName: authProvider.userProfile!.nombreCompleto,
                    userEmail: authProvider.user!.email!,
                  );

                  if (context.mounted) {
                    Navigator.of(context).pop();
                    ErrorHandler.showSuccessSnackbar(
                      context,
                      'Te uniste al equipo exitosamente',
                    );
                  }
                } catch (e) {
                  if (context.mounted) {
                    ErrorHandler.handleError(
                      context,
                      e,
                      customMessage: 'Error al unirse al equipo',
                    );
                  }
                }
              }
            },
            child: const Text('Unirse'),
          ),
        ],
      ),
    );
  }
}
