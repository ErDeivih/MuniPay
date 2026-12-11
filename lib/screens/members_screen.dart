import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/team_provider.dart';
import '../services/firestore_service.dart';
import '../models/models.dart';
import '../widgets/common_widgets.dart';
import '../widgets/user_photo_avatar.dart';
import '../utils/logger.dart';
import '../utils/error_handler.dart';

class TeamMembersScreen extends StatelessWidget {
  const TeamMembersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    // final firestoreService = FirestoreService(); // Removed unused variable
    final teamProvider = Provider.of<TeamProvider>(context);

    if (teamProvider.currentTeam == null) {

      return const Scaffold(
        body: Center(child: Text('No hay equipo seleccionado')),
      );
    }

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Miembros del Equipo'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Registrados'),
              Tab(text: 'Temporales'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _RegisteredMembersTab(teamId: teamProvider.currentTeam!.id),
            _TempPlayersTab(teamId: teamProvider.currentTeam!.id),
          ],
        ),
      ),
    );
  }
}

class _RegisteredMembersTab extends StatelessWidget {
  final String teamId;

  const _RegisteredMembersTab({required this.teamId});

  @override
  Widget build(BuildContext context) {
    final firestoreService = FirestoreService();
    final teamProvider = Provider.of<TeamProvider>(context);

    return StreamBuilder<List<TeamMember>>(
      stream: firestoreService.getTeamMembers(teamId),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const LoadingWidget();
        }

        if (snapshot.hasError) {
          return Center(child: Text('Error: ${snapshot.error}'));
        }

        final members = snapshot.data ?? [];

        if (members.isEmpty) {
          return const EmptyWidget(
            message: 'No hay miembros registrados',
            icon: Icons.people,
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: members.length,
          itemBuilder: (context, index) {
            final member = members[index];
            return CustomCard(
              child: Column(
                children: [
                  // Fila superior: Avatar, Nombre/Email y Badge de Rol
                  Row(
                    children: [
                      UserPhotoAvatar(
                        photoURL: member.userPhotoURL,
                        radius: 20,
                        defaultIcon: member.isAdmin ? Icons.admin_panel_settings : Icons.person,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              member.userName,
                              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.bold,
                                  ),
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              member.userEmail,
                              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: Colors.grey,
                                  ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: member.isAdmin
                              ? Colors.blue.withValues(alpha: 0.1)
                              : Colors.grey.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          member.isAdmin ? 'ADMIN' : 'JUGADOR',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: member.isAdmin ? Colors.blue : Colors.grey[700],
                          ),
                        ),
                      ),
                    ],
                  ),
                  
                  // Botones de acción (solo si es admin y no es el creador)
                  if (teamProvider.isAdmin && member.userId != teamProvider.currentTeam?.creadoPor) ...[
                    const SizedBox(height: 12),
                    const Divider(height: 1),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        // Promover o degradar
                        if (!member.isAdmin)
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () => _promoteToAdmin(context, member),
                              icon: const Icon(Icons.arrow_upward, size: 18),
                              label: const Text('Promover a Admin', style: TextStyle(fontSize: 12)),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.blue,
                                padding: const EdgeInsets.symmetric(vertical: 8),
                              ),
                            ),
                          )
                        else
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () => _demoteToPlayer(context, member),
                              icon: const Icon(Icons.arrow_downward, size: 18),
                              label: const Text('Degradar a Jugador', style: TextStyle(fontSize: 12)),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.orange,
                                padding: const EdgeInsets.symmetric(vertical: 8),
                              ),
                            ),
                          ),
                        const SizedBox(width: 8),
                        // Expulsar
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => _kickPlayer(context, member),
                            icon: const Icon(Icons.person_remove, size: 18),
                            label: const Text('Expulsar', style: TextStyle(fontSize: 12)),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.red,
                              padding: const EdgeInsets.symmetric(vertical: 8),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _kickPlayer(BuildContext context, TeamMember member) async {
    final teamProvider = Provider.of<TeamProvider>(context, listen: false);
    
    // Verificar si es el único administrador
    if (member.isAdmin) {
      final members = teamProvider.teamMembers;
      final adminCount = members.where((m) => m.isAdmin).length;
      
      if (adminCount <= 1) {
        if (context.mounted) {
          showDialog(
            context: context,
            builder: (context) => AlertDialog(
              title: const Text('⚠️ No se puede expulsar'),
              content: const Text(
                'No puedes expulsar al último administrador del equipo.\n\n'
                'Si deseas eliminar el equipo, hazlo desde Configuración.',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Entendido'),
                ),
              ],
            ),
          );
        }
        return;
      }
    }

    final shouldKick = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('⚠️ Expulsar Jugador'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '¿Estás seguro de expulsar a ${member.userName} del equipo?',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            const Text(
              'Al expulsar al jugador:',
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
            const SizedBox(height: 4),
            const Text(
              '• Se creará un jugador temporal con su nombre',
              style: TextStyle(fontSize: 12),
            ),
            const Text(
              '• Si tiene multas o pagos, se transferirán al temporal',
              style: TextStyle(fontSize: 12),
            ),
            const Text(
              '• Podrás eliminar el jugador temporal después',
              style: TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 16),
            const Text(
              'Esta acción NO se puede deshacer.',
              style: TextStyle(
                fontSize: 12,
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
            child: const Text('Expulsar'),
          ),
        ],
      ),
    );

    if (shouldKick == true && context.mounted) {
      
      try {
        await teamProvider.kickPlayer(
          userId: member.userId,
          userName: member.userName,
        );

        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('${member.userName} ha sido expulsado del equipo'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Error al expulsar jugador: ${e.toString()}'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }

  Future<void> _promoteToAdmin(BuildContext context, TeamMember member) async {
    final shouldPromote = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Promover a Admin'),
        content: Text(
          '¿Estás seguro de promover a ${member.userName} como administrador?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Promover'),
          ),
        ],
      ),
    );

    if (shouldPromote == true && context.mounted) {
      try {
        final teamProvider = Provider.of<TeamProvider>(context, listen: false);
        await teamProvider.updateMemberRole(
          userId: member.userId,
          newRole: 'admin',
        );

        if (context.mounted) {
          ErrorHandler.showSuccessSnackbar(context, 'Miembro promovido a admin');
        }
      } catch (e) {
        Logger.error('Error promoviendo miembro', error: e, tag: 'TEAM');
        if (context.mounted) {
          ErrorHandler.handleError(context, e, customMessage: 'Error al promover miembro a administrador');
        }
      }
    }
  }

  Future<void> _demoteToPlayer(BuildContext context, TeamMember member) async {
    final teamProvider = Provider.of<TeamProvider>(context, listen: false);
    
    // Verificar si es el único administrador
    final members = teamProvider.teamMembers;
    final adminCount = members.where((m) => m.isAdmin).length;
    
    if (adminCount <= 1) {
      if (context.mounted) {
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('⚠️ No se puede degradar'),
            content: const Text(
              'No puedes degradar al último administrador del equipo.\n\n'
              'Primero debes promover a otro miembro como administrador.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Entendido'),
              ),
            ],
          ),
        );
      }
      return;
    }

    final shouldDemote = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Degradar a Jugador'),
        content: Text(
          '¿Estás seguro de degradar a ${member.userName} a jugador normal?\n\nPerderá todos los permisos de administrador.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(foregroundColor: Colors.orange),
            child: const Text('Degradar'),
          ),
        ],
      ),
    );

    if (shouldDemote == true && context.mounted) {
      try {
        final teamProvider = Provider.of<TeamProvider>(context, listen: false);
        await teamProvider.updateMemberRole(
          userId: member.userId,
          newRole: 'jugador',
        );

        if (context.mounted) {
          ErrorHandler.showSuccessSnackbar(context, 'Miembro degradado a jugador');
        }
      } catch (e) {
        Logger.error('Error degradando miembro', error: e, tag: 'TEAM');
        if (context.mounted) {
          ErrorHandler.handleError(context, e, customMessage: 'Error al degradar miembro a jugador');
        }
      }
    }
  }
}

class _TempPlayersTab extends StatelessWidget {
  final String teamId;

  const _TempPlayersTab({required this.teamId});

  @override
  Widget build(BuildContext context) {
    final firestoreService = FirestoreService();
    final teamProvider = Provider.of<TeamProvider>(context);

    return StreamBuilder<List<TempPlayer>>(
      stream: firestoreService.getTempPlayers(teamId),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const LoadingWidget();
        }

        if (snapshot.hasError) {
          return Center(child: Text('Error: ${snapshot.error}'));
        }

        final tempPlayers = snapshot.data ?? [];

        if (tempPlayers.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const EmptyWidget(
                  message: 'No hay jugadores temporales',
                  icon: Icons.person_outline,
                ),
                if (teamProvider.isAdmin) ...[
                  const SizedBox(height: 24),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 32),
                    child: CustomButton(
                      text: 'Añadir Jugador Temporal',
                      onPressed: () => _showCreateTempPlayerDialog(context),
                    ),
                  ),
                ],
              ],
            ),
          );
        }

        return Column(
          children: [
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: tempPlayers.length,
                itemBuilder: (context, index) {
                  final player = tempPlayers[index];
                  final initial = player.nombre.isNotEmpty 
                      ? player.nombre[0].toUpperCase() 
                      : '?';
                  
                  return CustomCard(
                    child: Row(
                      children: [
                        CircleAvatar(
                          backgroundColor: Colors.orange.withValues(alpha: 0.3),
                          child: Text(
                            initial,

                            style: const TextStyle(
                              color: Colors.orange,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                player.nombreCompleto,
                                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                      fontWeight: FontWeight.bold,
                                    ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Jugador temporal',
                                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                      color: Colors.grey,
                                    ),
                              ),
                            ],
                          ),
                        ),
                        if (teamProvider.isAdmin) ...[
                          IconButton(
                            icon: const Icon(Icons.link, color: Colors.blue),
                            tooltip: 'Vincular con usuario registrado',
                            onPressed: () => _showLinkPlayerDialog(context, player),
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete, color: Colors.red),
                            tooltip: 'Eliminar',
                            onPressed: () => _showDeleteConfirmation(context, player),
                          ),
                        ],
                      ],
                    ),
                  );
                },
              ),
            ),
            if (teamProvider.isAdmin)
              Padding(
                padding: const EdgeInsets.all(16),
                child: CustomButton(
                  text: 'Añadir Jugador Temporal',
                  onPressed: () => _showCreateTempPlayerDialog(context),
                ),
              ),
          ],
        );
      },
    );
  }

  void _showLinkPlayerDialog(BuildContext context, TempPlayer player) {
    final firestoreService = FirestoreService();
    
    showDialog<TeamMember?>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Vincular Jugador Temporal'),
        content: SizedBox(
          width: double.maxFinite,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Selecciona un usuario registrado para vincular con ${player.nombreCompleto}:',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 16),
              StreamBuilder<List<TeamMember>>(
                stream: firestoreService.getTeamMembers(teamId),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  if (snapshot.hasError) {
                    return Text('Error: ${snapshot.error}');
                  }

                  final members = snapshot.data ?? [];
                  
                  if (members.isEmpty) {
                    return const Text('No hay usuarios registrados disponibles');
                  }

                  return Container(
                    constraints: const BoxConstraints(maxHeight: 300),
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: members.length,
                      itemBuilder: (context, index) {
                        final member = members[index];
                        return ListTile(
                          leading: UserPhotoAvatar(
                            photoURL: member.userPhotoURL,
                            radius: 20,
                            defaultIcon: Icons.person,
                          ),
                          title: Text(member.userName),
                          subtitle: Text(member.userEmail),
                          onTap: () {
                            Logger.debug('Usuario seleccionado para vincular: ${member.userId} - ${member.userName}', 'UI');
                            Navigator.of(context).pop(member);
                          },
                        );
                      },
                    ),
                  );
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancelar'),
          ),
        ],
      ),
    ).then((selectedMember) async {
      if (selectedMember != null) {
        Logger.debug('Miembro seleccionado, mostrando confirmación', 'UI');
        if (!context.mounted) return;
        await _confirmAndLinkPlayer(context, player, selectedMember);
      } else {
        Logger.debug('Selección cancelada', 'UI');
      }
    });
  }

  Future<void> _confirmAndLinkPlayer(
    BuildContext context,
    TempPlayer tempPlayer,
    TeamMember registeredUser,
  ) async {
    final shouldLink = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirmar Vinculación'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Vincular jugador temporal:',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Colors.grey,
                  ),
            ),
            Text(
              tempPlayer.nombreCompleto,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 16),
            Text(
              'Con usuario registrado:',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Colors.grey,
                  ),
            ),
            Text(
              registeredUser.userName,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.orange.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.orange.withValues(alpha: 0.3)),
                ),
                child: Row(

                children: [
                  const Icon(Icons.info_outline, color: Colors.orange, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Todas las multas del jugador temporal se transferirán al usuario registrado.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Vincular'),
          ),
        ],
      ),
    );

    if (shouldLink == true && context.mounted) {
      Logger.team('Iniciando vinculación - TempPlayer: ${tempPlayer.id}, RegisteredUser: ${registeredUser.userId}');
      
      try {
        final firestoreService = FirestoreService();
        
        Logger.debug('Llamando a linkTempPlayerToUser', 'TEAM');
        
        await firestoreService.linkTempPlayerToUser(
          tempPlayerId: tempPlayer.id,
          userId: registeredUser.userId,
          userName: registeredUser.userName,
        );

        Logger.team('Vinculación completada exitosamente');

        if (context.mounted) {
          ErrorHandler.showSuccessSnackbar(
            context,
            'Jugador temporal vinculado con ${registeredUser.userName}',
          );
        }
      } catch (e) {
        Logger.error('Error en vinculación', error: e, tag: 'TEAM');
        
        if (context.mounted) {
          ErrorHandler.handleError(
            context,
            e,
            customMessage: 'Error al vincular jugador',
          );
        }
      }
    }
  }

  void _showCreateTempPlayerDialog(BuildContext context) {
    final nombreController = TextEditingController();
    final apellidoController = TextEditingController();
    final formKey = GlobalKey<FormState>();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Nuevo Jugador Temporal'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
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
                label: 'Apellido',
                controller: apellidoController,
                validator: (value) {
                  if (value == null || value.isEmpty) return 'Requerido';
                  return null;
                },
              ),
            ],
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
                  await firestoreService.createTempPlayer(
                    teamId: teamId,
                    nombre: nombreController.text.trim(),
                    apellido: apellidoController.text.trim(),
                  );

                  if (context.mounted) {
                    Navigator.of(context).pop();
                    ErrorHandler.showSuccessSnackbar(context, 'Jugador temporal creado');
                  }
                } catch (e) {
                  Logger.error('Error creando jugador temporal', error: e, tag: 'TEAM');
                  if (context.mounted) {
                    ErrorHandler.handleError(context, e, customMessage: 'Error al crear jugador temporal');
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

  void _showDeleteConfirmation(BuildContext context, TempPlayer player) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.warning, color: Colors.red),
            SizedBox(width: 8),
            Text('Eliminar Jugador Temporal'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '¿Estás seguro de eliminar a ${player.nombreCompleto}?',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            const Text(
              '⚠️ ADVERTENCIA:',
              style: TextStyle(
                color: Colors.red,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Todas las multas asociadas a este jugador temporal serán eliminadas permanentemente.',
              style: TextStyle(fontSize: 14),
            ),
            const SizedBox(height: 16),
            const Text(
              'Esta acción NO se puede deshacer.',
              style: TextStyle(
                color: Colors.red,
                fontSize: 13,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () async {
              final firestoreService = FirestoreService();
              try {
                await firestoreService.deleteTempPlayer(player.id);
                if (context.mounted) {
                  Navigator.of(context).pop();
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Jugador temporal eliminado')),
                  );
                }
              } catch (e) {
                Logger.error('Error eliminando jugadores temporales', error: e, tag: 'TEAM');
                if (context.mounted) {
                  Navigator.of(context).pop();
                  ErrorHandler.handleError(context, e, customMessage: 'Error al eliminar jugadores temporales');
                }
              }
            },
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Eliminar Todo'),
          ),
        ],
      ),
    );
  }
}
