import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:image_picker/image_picker.dart';
import '../providers/auth_provider.dart';
import '../providers/team_provider.dart';
import '../services/firestore_service.dart';
import '../services/backup_service.dart';
import '../services/team_photo_service.dart';
import '../services/route_service.dart';
// import '../widgets/common_widgets.dart'; // Removed unused import
import '../widgets/team_photo_avatar.dart';
import '../widgets/user_photo_avatar.dart';
import '../models/models.dart';
import '../utils/error_handler.dart';
import '../utils/logger.dart';

import 'auth_screen.dart';
import 'team_selection_screen.dart';
import 'sanctions_screen.dart';
import 'members_screen.dart';
import 'audit_logs_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final teamProvider = Provider.of<TeamProvider>(context);
    final userProfile = authProvider.userProfile;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Configuración'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (userProfile != null) ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    UserPhotoAvatar(
                      photoURL: userProfile.photoURL,
                      radius: 40,
                      defaultIcon: Icons.person,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      userProfile.nombreCompleto,
                      style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                    ),
                    Text(
                      userProfile.email,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: Colors.grey,
                          ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],
          
          // Editar Perfil
          _SettingsSection(
            title: 'Perfil',
            items: [
              _SettingsItem(
                icon: Icons.edit,
                title: 'Editar Perfil',
                subtitle: 'Cambiar nombre y apellidos',
                onTap: () => _showEditProfileDialog(context),
              ),
            ],
          ),
          const SizedBox(height: 16),
          
          // FOTOS DESHABILITADAS: Región Firebase no permite Storage gratuito
          // Para habilitar, descomentar las siguientes líneas:
          /*
          if (teamProvider.isAdmin && teamProvider.currentTeam != null) ...[
            _TeamPhotoSection(team: teamProvider.currentTeam!),
            const SizedBox(height: 16),
          ],
          */
          
          _SettingsSection(
            title: 'Equipo',
            items: [
              _SettingsItem(
                icon: Icons.swap_horiz,
                title: 'Cambiar Equipo',
                onTap: () {
                  teamProvider.clearTeam();
                  Navigator.of(context).pushReplacement(
                    MaterialPageRoute(builder: (_) => const TeamSelectionScreen()),
                  );
                },
              ),
              if (teamProvider.isAdmin) ...[
                _ToggleSettingsItem(
                  icon: Icons.bar_chart,
                  title: 'Permitir gráficas a jugadores',
                  teamProvider: teamProvider,
                ),
                _SettingsItem(
                  icon: Icons.list,
                  title: 'Catálogo de Sanciones',
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const SanctionCatalogScreen()),
                  ),
                ),
                _SettingsItem(
                  icon: Icons.people,
                  title: 'Miembros del Equipo',
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const TeamMembersScreen()),
                  ),
                ),
                _SettingsItem(
                  icon: Icons.qr_code,
                  title: 'Código de Invitación',
                  onTap: () => _showInvitationCodeDialog(context),
                ),
                _SettingsItem(
                  icon: Icons.cloud_download,
                  title: 'Descargar Backup Completo',
                  onTap: () => _exportSummary(context),
                ),
                // TEMPORALMENTE DESACTIVADO - Historial de Acciones
                // _SettingsItem(
                //   icon: Icons.list_alt,
                //   title: 'Historial de Acciones',
                //   subtitle: 'Ver todas las modificaciones realizadas',
                //   onTap: () => Navigator.of(context).push(
                //     MaterialPageRoute(
                //       builder: (_) => AuditLogsScreen(teamId: teamProvider.currentTeam!.id),
                //     ),
                //   ),
                // ),
              ],
            ],
          ),
          
          _SettingsSection(
            title: 'Cuenta',
            items: [
              _SettingsItem(                icon: Icons.link,
                title: 'Métodos de Inicio de Sesión',
                subtitle: _getLinkedProvidersText(authProvider),
                onTap: () => _showLinkAccountDialog(context, authProvider),
              ),
              _SettingsItem(                icon: Icons.exit_to_app,
                title: 'Abandonar Equipo',
                onTap: () => _showLeaveTeamDialog(context),
                textColor: Colors.orange,
              ),
              _SettingsItem(
                icon: Icons.logout,
                title: 'Cerrar Sesión',
                onTap: () async {
                  final shouldLogout = await showDialog<bool>(
                    context: context,
                    builder: (context) => AlertDialog(
                      title: const Text('Cerrar Sesión'),
                      content: const Text('¿Estás seguro que quieres cerrar sesión?'),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.of(context).pop(false),
                          child: const Text('Cancelar'),
                        ),
                        TextButton(
                          onPressed: () => Navigator.of(context).pop(true),
                          child: const Text('Cerrar Sesión'),
                        ),
                      ],
                    ),
                  );

                  if (shouldLogout == true) {
                    try {
                      // Limpiar ruta guardada al hacer logout
                      await RouteService.clearRoute();
                      await authProvider.signOut();
                      // Esperar a que se actualice el estado
                      await Future.delayed(const Duration(milliseconds: 300));
                      if (context.mounted) {
                        // Navegar directamente a AuthScreen en lugar de SplashScreen
                        Navigator.of(context).pushAndRemoveUntil(
                          MaterialPageRoute(builder: (_) => const AuthScreen()),
                          (route) => false,
                        );
                      }
                    } catch (e) {
                      Logger.error('Error al cerrar sesión', error: e, tag: 'SETTINGS');
                      if (context.mounted) {
                        // Forzar navegación a AuthScreen incluso si hay error
                        Navigator.of(context).pushAndRemoveUntil(
                          MaterialPageRoute(builder: (_) => const AuthScreen()),
                          (route) => false,
                        );
                      }
                    }
                  }
                },
                textColor: Colors.red,
              ),
            ],
          ),
        ],
      ),
    );
  }

  // Función _showEditProfileDialog eliminada - causaba inconsistencias en registros existentes
  
  void _showEditProfileDialog(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final teamProvider = Provider.of<TeamProvider>(context, listen: false);
    final firestoreService = FirestoreService();
    final userProfile = authProvider.userProfile;

    if (userProfile == null) return;

    final nombreController = TextEditingController(text: userProfile.nombre);
    final apellidoController = TextEditingController(text: userProfile.apellido);

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Editar Perfil'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nombreController,
                decoration: const InputDecoration(
                  labelText: 'Nombre *',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: apellidoController,
                decoration: const InputDecoration(
                  labelText: 'Apellidos *',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Al cambiar tu nombre, se actualizará en todos los equipos.',
                style: TextStyle(fontSize: 12, color: Colors.grey),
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
              final nombre = nombreController.text.trim();
              final apellido = apellidoController.text.trim();

              if (nombre.isEmpty || apellido.isEmpty) {
                ErrorHandler.showErrorSnackbar(context, 'Nombre y apellidos son obligatorios');
                return;
              }

              try {
                // 1. Actualizar perfil en users collection
                await authProvider.updateProfile(
                  nombre: nombre,
                  apellido: apellido,
                );

                // 2. Actualizar userName en TODOS los teamMembers del usuario
                final newUserName = '$nombre $apellido';
                await firestoreService.updateUserNameInAllTeams(
                  userId: userProfile.id,
                  newUserName: newUserName,
                );

                if (context.mounted) {
                  Navigator.of(context).pop();
                  ErrorHandler.showSuccessSnackbar(context, 'Perfil actualizado correctamente');
                  
                  // Recargar perfil
                  await authProvider.reloadUserProfile();
                  
                  // Recargar miembros del equipo para reflejar el cambio
                  if (teamProvider.currentTeam != null) {
                    teamProvider.notifyListeners();
                  }
                }
              } catch (e) {
                Logger.error('Error actualizando perfil', error: e, tag: 'SETTINGS');
                if (context.mounted) {
                  ErrorHandler.handleError(context, e, customMessage: 'Error al actualizar perfil');
                }
              }
            },
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
  }
  
  void _showLeaveTeamDialog(BuildContext context) async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final teamProvider = Provider.of<TeamProvider>(context, listen: false);
    final userProfile = authProvider.userProfile;
    final currentTeam = teamProvider.currentTeam;

    if (userProfile == null || currentTeam == null) return;

    final firestoreService = FirestoreService();
    
    // Verificar si el usuario tiene multas pendientes
    final stats = await firestoreService.getPlayerStats(
      currentTeam.id,
      userProfile.id,
    );
    final hasPendingFines = (stats['totalDebt'] ?? 0) > 0;

    // Verificar si es admin y cuántos admins hay
    final isUserAdmin = teamProvider.isAdmin;
    int adminCount = 0;
    List<TeamMember> nonAdminMembers = [];
    
    if (isUserAdmin) {
      // Obtener todos los miembros activos del equipo
      final membersSnapshot = await firestoreService.db
          .collection('teamMembers')
          .where('teamId', isEqualTo: currentTeam.id)
          .where('estado', isEqualTo: 'activo')
          .get();
      
      final allMembers = membersSnapshot.docs
          .map((doc) => TeamMember.fromFirestore(doc))
          .toList();
      
      // Contar admins y obtener no-admins
      for (var member in allMembers) {
        if (member.isAdmin) {
          adminCount++;
        } else {
          nonAdminMembers.add(member);
        }
      }
    }

    if (!context.mounted) return;

    // Si es el último admin, mostrar opciones especiales
    if (isUserAdmin && adminCount == 1) {
      _showLastAdminOptions(context, currentTeam, userProfile, nonAdminMembers, hasPendingFines);
      return;
    }

    // Flujo normal de abandonar equipo
    final shouldLeave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Abandonar Equipo'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('¿Estás seguro que quieres abandonar este equipo?'),
            const SizedBox(height: 16),
            if (hasPendingFines) ...[
              const Text(
                '⚠️ Tienes multas pendientes',
                style: TextStyle(
                  color: Colors.orange,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Se creará un jugador temporal con tu nombre para mantener el registro de tus multas.',
                style: TextStyle(fontSize: 13),
              ),
            ],
            const SizedBox(height: 16),
            const Text(
              'Esta acción no se puede deshacer.',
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
            style: TextButton.styleFrom(
              foregroundColor: Colors.red,
            ),
            child: const Text('Abandonar'),
          ),
        ],
      ),
    );

    if (shouldLeave == true && context.mounted) {
      await _executeLeaveTeam(context, currentTeam.id, userProfile.id, userProfile.nombreCompleto);
    }
  }

  void _showLastAdminOptions(
    BuildContext context,
    Team currentTeam,
    UserProfile userProfile,
    List<TeamMember> nonAdminMembers,
    bool hasPendingFines,
  ) async {
    final option = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Eres el último administrador'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Como último administrador del equipo, debes elegir:',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            if (hasPendingFines) ...[
              const Text(
                '⚠️ Tienes multas pendientes',
                style: TextStyle(color: Colors.orange, fontSize: 13),
              ),
              const Text(
                'Se creará un jugador temporal si abandonas el equipo.',
                style: TextStyle(fontSize: 12),
              ),
              const SizedBox(height: 16),
            ],
            const ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.person_add, color: Colors.blue),
              title: Text('Designar nuevo administrador'),
              subtitle: Text('Elige un miembro para promover antes de salir'),
            ),
            const Divider(),
            const ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.delete_forever, color: Colors.red),
              title: Text('Borrar equipo'),
              subtitle: Text('Eliminar el equipo completamente'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop('cancel'),
            child: const Text('Cancelar'),
          ),
          if (nonAdminMembers.isNotEmpty)
            TextButton(
              onPressed: () => Navigator.of(context).pop('promote'),
              child: const Text('Designar Admin'),
            ),
          TextButton(
            onPressed: () => Navigator.of(context).pop('delete'),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Borrar Equipo'),
          ),
        ],
      ),
    );

    if (!context.mounted) return;

    if (option == 'promote' && nonAdminMembers.isNotEmpty) {
      await _showPromoteMemberDialog(context, currentTeam, userProfile, nonAdminMembers);
    } else if (option == 'delete') {
      await _confirmDeleteTeam(context, currentTeam, userProfile);
    }
  }

  Future<void> _showPromoteMemberDialog(
    BuildContext context,
    Team currentTeam,
    UserProfile userProfile,
    List<TeamMember> nonAdminMembers,
  ) async {
    final selectedMember = await showDialog<TeamMember>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Seleccionar nuevo administrador'),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: nonAdminMembers.length,
            itemBuilder: (context, index) {
              final member = nonAdminMembers[index];
              return ListTile(
                leading: CircleAvatar(
                  child: Text(member.userName[0].toUpperCase()),
                ),
                title: Text(member.userName),
                subtitle: Text(member.userEmail),
                onTap: () => Navigator.of(context).pop(member),
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancelar'),
          ),
        ],
      ),
    );

    if (selectedMember != null && context.mounted) {
      try {
        // Mostrar loading
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (context) => const AlertDialog(
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(),
                SizedBox(height: 16),
                Text('Promoviendo a administrador...'),
              ],
            ),
          ),
        );

        final firestoreService = FirestoreService();
        
        // Promover al nuevo admin
        await firestoreService.updateMemberRole(
          teamId: currentTeam.id,
          userId: selectedMember.userId,
          newRole: 'admin',
        );

        if (context.mounted) {
          Navigator.of(context).pop(); // Cerrar loading
          
          // Ahora abandonar el equipo
          await _executeLeaveTeam(context, currentTeam.id, userProfile.id, userProfile.nombreCompleto);
        }
      } catch (e) {
        Logger.error('Error al abandonar equipo', error: e, tag: 'TEAM');
        if (context.mounted) {
          Navigator.of(context).pop(); // Cerrar loading
          ErrorHandler.handleError(context, e, customMessage: 'Error al abandonar el equipo');
        }
      }
    }
  }

  Future<void> _confirmDeleteTeam(
    BuildContext context,
    Team currentTeam,
    UserProfile userProfile,
  ) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('⚠️ Confirmar borrado'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '¿Estás seguro que quieres borrar el equipo "${currentTeam.nombre}"?',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            const Text(
              'Se eliminarán permanentemente:',
              style: TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 8),
            const Text('• Todas las sanciones', style: TextStyle(fontSize: 13)),
            const Text('• Todas las multas', style: TextStyle(fontSize: 13)),
            const Text('• Todos los pagos', style: TextStyle(fontSize: 13)),
            const Text('• Todos los jugadores temporales', style: TextStyle(fontSize: 13)),
            const Text('• Todos los miembros', style: TextStyle(fontSize: 13)),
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
            child: const Text('Borrar Todo'),
          ),
        ],
      ),
    );

    if (confirm == true && context.mounted) {
      await _executeLeaveTeam(context, currentTeam.id, userProfile.id, userProfile.nombreCompleto);
    }
  }

  Future<void> _executeLeaveTeam(
    BuildContext context,
    String teamId,
    String userId,
    String userName,
  ) async {
    try {
      // Mostrar loading
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const AlertDialog(
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 16),
              Text('Procesando...'),
            ],
          ),
        ),
      );

      final firestoreService = FirestoreService();
      await firestoreService.leaveTeam(
        teamId: teamId,
        userId: userId,
        userName: userName,
      );

      if (context.mounted) {
        Navigator.of(context).pop(); // Cerrar loading
        final teamProvider = Provider.of<TeamProvider>(context, listen: false);
        teamProvider.clearTeam();
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const TeamSelectionScreen()),
        );
      }
    } catch (e) {
      Logger.error('Error al borrar equipo', error: e, tag: 'TEAM');
      if (context.mounted) {
        Navigator.of(context).pop(); // Cerrar loading
        ErrorHandler.handleError(context, e, customMessage: 'Error al borrar el equipo');
      }
    }
  }
  
  void _showInvitationCodeDialog(BuildContext context) {
    final teamProvider = Provider.of<TeamProvider>(context, listen: false);
    final firestoreService = FirestoreService();

    if (teamProvider.currentTeam == null) return;

    showDialog(
      context: context,
      builder: (context) => StreamBuilder<Team?>(
        stream: firestoreService.db
            .collection('teams')
            .doc(teamProvider.currentTeam!.id)
            .snapshots()
            .map((doc) => doc.exists ? Team.fromFirestore(doc) : null),
        builder: (context, snapshot) {
          final team = snapshot.data ?? teamProvider.currentTeam;
          
          return AlertDialog(
            title: const Text('Código de Invitación'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  team?.invitationCode ?? 'Cargando...',
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        letterSpacing: 4,
                      ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Comparte este código con otros jugadores para que se unan al equipo.',
                  textAlign: TextAlign.center,
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Cerrar'),
              ),
              TextButton(
                onPressed: () async {
                  try {
                    await teamProvider.generateNewInvitationCode();
                    if (context.mounted) {
                      ErrorHandler.showSuccessSnackbar(context, 'Nuevo código generado');
                    }
                  } catch (e) {
                    Logger.error('Error al generar código de invitación', error: e, tag: 'TEAM');
                    if (context.mounted) {
                      ErrorHandler.handleError(context, e, customMessage: 'Error al generar nuevo código');
                    }
                  }
                },
                child: const Text('Generar Nuevo'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _exportSummary(BuildContext context) async {
    final teamProvider = Provider.of<TeamProvider>(context, listen: false);
    if (teamProvider.currentTeam == null) return;

    try {
      // Mostrar loading
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const AlertDialog(
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 16),
              Text('Exportando backup completo...'),
              SizedBox(height: 8),
              Text(
                'Esto puede tardar un momento',
                style: TextStyle(fontSize: 12, color: Colors.grey),
              ),
            ],
          ),
        ),
      );

      final backupService = BackupService();
      final team = teamProvider.currentTeam!;
      
      // Generar backup completo
      final fileName = await backupService.exportarBackupCompleto(team.id);

      // Cerrar loading
      if (context.mounted) Navigator.of(context).pop();

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('✅ Backup exportado: $fileName'),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 4),
            action: SnackBarAction(
              label: 'OK',
              textColor: Colors.white,
              onPressed: () {},
            ),
          ),
        );
      }
    } catch (e) {
      Logger.error('Error al exportar backup', error: e, tag: 'BACKUP');
      if (context.mounted) {
        Navigator.of(context).pop(); // Cerrar loading
        ErrorHandler.handleError(
          context,
          e,
          customMessage: 'Error al exportar el backup completo',
        );
      }
    }
  }

  Future<void> _toggleJugadoresVerGraficas(
    BuildContext context,
    TeamProvider teamProvider,
    bool newValue,
  ) async {
    try {
      final teamId = teamProvider.currentTeam?.id;
      if (teamId == null) return;

      await FirestoreService.updateTeamField(
        teamId: teamId,
        field: 'jugadoresVerGraficas',
        value: newValue,
      );

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              newValue
                  ? 'Los jugadores ahora pueden ver las gráficas'
                  : 'Solo los admins pueden ver las gráficas',
            ),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      Logger.error('Error al actualizar permiso de gráficas', error: e, tag: 'SETTINGS');
      if (context.mounted) {
        ErrorHandler.handleError(
          context,
          e,
          customMessage: 'Error al actualizar la configuración',
        );
      }
    }
  }

  String _getLinkedProvidersText(AuthProvider authProvider) {
    final providers = authProvider.getLinkedProviders();
    if (providers.isEmpty) return 'Ninguno';
    
    final List<String> providerNames = [];
    for (var provider in providers) {
      if (provider == 'google.com') {
        providerNames.add('Google');
      } else if (provider == 'password') {
        providerNames.add('Email/Contraseña');
      } else {
        providerNames.add(provider);
      }
    }
    
    return providerNames.join(', ');
  }

  void _showLinkAccountDialog(BuildContext context, AuthProvider authProvider) {
    final providers = authProvider.getLinkedProviders();
    final hasGoogle = providers.contains('google.com');
    final hasPassword = providers.contains('password');

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Métodos de Inicio de Sesión'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Vincula múltiples métodos para acceder a tu cuenta:',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),
              
              // Google
              ListTile(
                leading: Icon(
                  hasGoogle ? Icons.check_circle : Icons.circle_outlined,
                  color: hasGoogle ? Colors.green : Colors.grey,
                ),
                title: const Text('Google'),
                trailing: hasGoogle
                    ? IconButton(
                        icon: const Icon(Icons.link_off, color: Colors.red),
                        onPressed: () => _confirmUnlink(ctx, authProvider, 'google.com', 'Google'),
                      )
                    : ElevatedButton(
                        onPressed: () => _linkGoogle(ctx, authProvider),
                        child: const Text('Vincular'),
                      ),
              ),
              
              // Email/Password
              ListTile(
                leading: Icon(
                  hasPassword ? Icons.check_circle : Icons.circle_outlined,
                  color: hasPassword ? Colors.green : Colors.grey,
                ),
                title: const Text('Email/Contraseña'),
                trailing: hasPassword
                    ? IconButton(
                        icon: const Icon(Icons.link_off, color: Colors.red),
                        onPressed: () => _confirmUnlink(ctx, authProvider, 'password', 'Email/Contraseña'),
                      )
                    : ElevatedButton(
                        onPressed: () => _linkEmailPassword(ctx, authProvider),
                        child: const Text('Vincular'),
                      ),
              ),
              
              if (providers.length > 1) ...[
                const SizedBox(height: 16),
                const Text(
                  '✅ Puedes iniciar sesión con cualquiera de los métodos vinculados',
                  style: TextStyle(fontSize: 12, color: Colors.green),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cerrar'),
          ),
        ],
      ),
    );
  }

  void _linkGoogle(BuildContext dialogContext, AuthProvider authProvider) async {
    Navigator.pop(dialogContext); // Cerrar diálogo actual
    
    try {
      await authProvider.linkGoogleAccount();
      
      if (dialogContext.mounted) {
        ScaffoldMessenger.of(dialogContext).showSnackBar(
          const SnackBar(
            content: Text('✅ Google vinculado exitosamente'),
            backgroundColor: Colors.green,
          ),
        );
        
        // Reabrir modal con estado actualizado
        await Future.delayed(const Duration(milliseconds: 500));
        if (dialogContext.mounted) {
          _showLinkAccountDialog(dialogContext, authProvider);
        }
      }
    } catch (e) {
      if (dialogContext.mounted) {
        ErrorHandler.handleError(
          dialogContext,
          e,
          customMessage: 'Error vinculando Google',
        );
      }
    }
  }

  void _linkEmailPassword(BuildContext dialogContext, AuthProvider authProvider) async {
    final passwordController = TextEditingController();
    final confirmPasswordController = TextEditingController();
    final formKey = GlobalKey<FormState>();
    
    // Obtener email actual del usuario autenticado
    final currentEmail = authProvider.user?.email ?? '';

    final result = await showDialog<String>(
      context: dialogContext,
      builder: (ctx) => AlertDialog(
        title: const Text('Vincular Email/Contraseña'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Email de la cuenta:',
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey[600],
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                currentEmail,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Crea una contraseña para poder iniciar sesión también con Email/Contraseña:',
                style: TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: passwordController,
                decoration: const InputDecoration(
                  labelText: 'Contraseña',
                  border: OutlineInputBorder(),
                  helperText: 'Mínimo 6 caracteres',
                ),
                obscureText: true,
                validator: (value) {
                  if (value == null || value.isEmpty) return 'Ingresa una contraseña';
                  if (value.length < 6) return 'Mínimo 6 caracteres';
                  return null;
                },
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: confirmPasswordController,
                decoration: const InputDecoration(
                  labelText: 'Confirmar contraseña',
                  border: OutlineInputBorder(),
                ),
                obscureText: true,
                validator: (value) {
                  if (value == null || value.isEmpty) return 'Confirma tu contraseña';
                  if (value != passwordController.text) return 'Las contraseñas no coinciden';
                  return null;
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.pop(ctx, passwordController.text);
              }
            },
            child: const Text('Vincular'),
          ),
        ],
      ),
    );

    if (result != null && dialogContext.mounted) {
      try {
        await authProvider.linkEmailPassword(currentEmail, result);
        
        if (dialogContext.mounted) {
          ScaffoldMessenger.of(dialogContext).showSnackBar(
            const SnackBar(
              content: Text('✅ Email/Contraseña vinculado exitosamente'),
              backgroundColor: Colors.green,
            ),
          );
          
          // Reabrir modal con estado actualizado
          await Future.delayed(const Duration(milliseconds: 500));
          if (dialogContext.mounted) {
            _showLinkAccountDialog(dialogContext, authProvider);
          }
        }
      } catch (e) {
        if (dialogContext.mounted) {
          ErrorHandler.handleError(
            dialogContext,
            e,
            customMessage: 'Error vinculando Email/Contraseña',
          );
        }
      }
    }
  }

  void _confirmUnlink(BuildContext dialogContext, AuthProvider authProvider, String providerId, String providerName) async {
    final confirm = await showDialog<bool>(
      context: dialogContext,
      builder: (ctx) => AlertDialog(
        title: const Text('Desvincular método'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('¿Desvincular $providerName?'),
            const SizedBox(height: 16),
            const Text(
              'Debes mantener al menos un método de inicio de sesión.',
              style: TextStyle(fontSize: 12, color: Colors.orange),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Desvincular'),
          ),
        ],
      ),
    );

    if (confirm == true && dialogContext.mounted) {
      try {
        await authProvider.unlinkProvider(providerId);
        
        if (dialogContext.mounted) {
          Navigator.pop(dialogContext); // Cerrar diálogo de confirmación
          ScaffoldMessenger.of(dialogContext).showSnackBar(
            SnackBar(
              content: Text('✅ $providerName desvinculado'),
              backgroundColor: Colors.green,
            ),
          );
          
          // Reabrir modal con estado actualizado
          await Future.delayed(const Duration(milliseconds: 500));
          if (dialogContext.mounted) {
            _showLinkAccountDialog(dialogContext, authProvider);
          }
        }
      } catch (e) {
        if (dialogContext.mounted) {
          ErrorHandler.handleError(
            dialogContext,
            e,
            customMessage: 'Error desvinculando $providerName',
          );
        }
      }
    }
  }
}

class _SettingsSection extends StatelessWidget {
  final String title;
  final List<Widget> items;

  const _SettingsSection({
    required this.title,
    required this.items,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Text(
            title,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  color: Theme.of(context).primaryColor,
                  fontWeight: FontWeight.bold,
                ),
          ),
        ),
        Card(
          margin: const EdgeInsets.only(bottom: 16),
          child: Column(
            children: items,
          ),
        ),
      ],
    );
  }
}

class _SettingsItem extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;
  final Color? textColor;
  final Widget? trailing;

  const _SettingsItem({
    required this.icon,
    required this.title,
    this.subtitle,
    required this.onTap,
    this.textColor,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon, color: textColor),
      title: Text(
        title,
        style: TextStyle(color: textColor),
      ),
      subtitle: subtitle != null
          ? Text(
              subtitle!,
              style: const TextStyle(fontSize: 12, color: Colors.grey),
            )
          : null,
      trailing: trailing ?? const Icon(Icons.chevron_right),
      onTap: onTap,
    );
  }
}

/// Widget stateful para el toggle de gráficas con actualización inmediata
class _ToggleSettingsItem extends StatefulWidget {
  final IconData icon;
  final String title;
  final TeamProvider teamProvider;

  const _ToggleSettingsItem({
    required this.icon,
    required this.title,
    required this.teamProvider,
  });

  @override
  State<_ToggleSettingsItem> createState() => _ToggleSettingsItemState();
}

class _ToggleSettingsItemState extends State<_ToggleSettingsItem> {
  bool _isLoading = false;

  Future<void> _toggle(bool newValue) async {
    if (_isLoading) return;
    
    setState(() {
      _isLoading = true;
    });

    try {
      final teamId = widget.teamProvider.currentTeam?.id;
      if (teamId == null) return;

      await FirestoreService.updateTeamField(
        teamId: teamId,
        field: 'jugadoresVerGraficas',
        value: newValue,
      );

      // Recargar el equipo para actualizar el estado del switch
      await widget.teamProvider.loadTeamById(teamId);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              newValue
                  ? 'Los jugadores ahora pueden ver las gráficas'
                  : 'Solo los admins pueden ver las gráficas',
            ),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      Logger.error('Error al actualizar permiso de gráficas', error: e, tag: 'SETTINGS');
      if (mounted) {
        ErrorHandler.handleError(
          context,
          e,
          customMessage: 'Error al actualizar la configuración',
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentValue = widget.teamProvider.currentTeam?.jugadoresVerGraficas ?? false;
    
    return ListTile(
      leading: Icon(widget.icon),
      title: Text(widget.title),
      subtitle: Text(
        currentValue
            ? 'Los jugadores pueden ver las gráficas'
            : 'Solo los admins pueden ver las gráficas',
        style: const TextStyle(fontSize: 12, color: Colors.grey),
      ),
      trailing: _isLoading
          ? const SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Switch(
              value: currentValue,
              onChanged: _toggle,
            ),
    );
  }
}

/// Sección para gestionar la foto del equipo (solo admins)
class _TeamPhotoSection extends StatefulWidget {
  final Team team;

  const _TeamPhotoSection({required this.team});

  @override
  State<_TeamPhotoSection> createState() => _TeamPhotoSectionState();
}

class _TeamPhotoSectionState extends State<_TeamPhotoSection> {
  final TeamPhotoService _photoService = TeamPhotoService();
  bool _isUploading = false;

  Future<void> _showPhotoOptions() async {
    showModalBottomSheet(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('Elegir de galería'),
              onTap: () {
                Navigator.pop(context);
                _pickImage(ImageSource.gallery);
              },
            ),
            ListTile(
              leading: const Icon(Icons.camera_alt),
              title: const Text('Tomar foto'),
              onTap: () {
                Navigator.pop(context);
                _pickImage(ImageSource.camera);
              },
            ),
            if (widget.team.photoUrl != null) ...[
              const Divider(),
              ListTile(
                leading: const Icon(Icons.delete, color: Colors.red),
                title: const Text('Eliminar foto', style: TextStyle(color: Colors.red)),
                onTap: () {
                  Navigator.pop(context);
                  _deletePhoto();
                },
              ),
            ],
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      setState(() => _isUploading = true);

      // Seleccionar imagen (puede ser XFile en móvil o PlatformFile en web)
      final dynamic image = source == ImageSource.gallery
          ? await _photoService.pickImageFromGallery()
          : await _photoService.pickImageFromCamera();

      if (image == null) {
        setState(() => _isUploading = false);
        return;
      }

      // Validar imagen
      final error = await _photoService.validateImage(image);
      if (error != null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error),
            backgroundColor: Colors.red,
          ),
        );
        setState(() => _isUploading = false);
        return;
      }

      // Subir imagen
      await _photoService.updateTeamPhoto(widget.team.id, image);

      if (mounted) {
        // Esperar un momento para asegurar que Firestore se actualice
        await Future.delayed(const Duration(milliseconds: 500));
        
        // Recargar equipo para obtener nueva foto
        final teamProvider = Provider.of<TeamProvider>(context, listen: false);
        final firestoreService = FirestoreService();
        final updatedTeamDoc = await firestoreService.db
            .collection('teams')
            .doc(widget.team.id)
            .get();
        if (updatedTeamDoc.exists) {
          final updatedTeam = Team.fromFirestore(updatedTeamDoc);
          teamProvider.setCurrentTeam(updatedTeam);
          
          // Forzar recarga del widget
          setState(() {});
        }

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('✅ Foto actualizada correctamente'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      Logger.error('Error al actualizar foto', error: e, tag: 'SETTINGS');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error al actualizar foto: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isUploading = false);
      }
    }
  }

  Future<void> _deletePhoto() async {
    // Confirmar eliminación
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Eliminar Foto'),
        content: const Text('¿Estás seguro que quieres eliminar la foto del equipo?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      setState(() => _isUploading = true);

      await _photoService.deleteTeamPhoto(widget.team.id);

      if (mounted) {
        // Recargar equipo
        final teamProvider = Provider.of<TeamProvider>(context, listen: false);
        final firestoreService = FirestoreService();
        final updatedTeamDoc = await firestoreService.db
            .collection('teams')
            .doc(widget.team.id)
            .get();
        if (updatedTeamDoc.exists) {
          final updatedTeam = Team.fromFirestore(updatedTeamDoc);
          teamProvider.setCurrentTeam(updatedTeam);
        }

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('✅ Foto eliminada correctamente'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      Logger.error('Error al eliminar foto', error: e, tag: 'SETTINGS');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error al eliminar foto: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isUploading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Text(
              'Foto del Equipo',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 16),
            Stack(
              children: [
                TeamPhotoEditable(
                  key: ValueKey(widget.team.photoUrl ?? 'no-photo'),
                  photoUrl: widget.team.photoUrl,
                  onTap: _isUploading ? () {} : _showPhotoOptions,
                  size: 120,
                ),
                if (_isUploading)
                  Positioned.fill(
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        shape: BoxShape.circle,
                      ),
                      child: const Center(
                        child: CircularProgressIndicator(
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              _isUploading
                  ? 'Subiendo foto...'
                  : 'Toca la foto para cambiarla',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Colors.grey,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}


// Las implementaciones completas están en archivos separados
// Ver: sanctions_screen.dart y members_screen.dart
