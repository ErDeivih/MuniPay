import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../providers/team_provider.dart';
import '../services/route_service.dart';
import '../utils/logger.dart';
import 'auth_screen.dart';
import 'team_selection_screen.dart';
import 'email_verification_screen.dart';
import 'home_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _checkAuthStatus();
  }

  Future<void> _checkAuthStatus() async {
    Logger.auth('Verificando estado de autenticación');
    
    await Future.delayed(const Duration(seconds: 1));
    
    if (!mounted) return;
    
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final teamProvider = Provider.of<TeamProvider>(context, listen: false);
    // Capturar el Navigator antes de los awaits: el BuildContext puede caducar.
    final navigator = Navigator.of(context);
    
    Logger.debug('Esperando carga inicial... isLoading: ${authProvider.isLoading}', 'AUTH');
    
    // Esperar a que termine la carga inicial
    while (authProvider.isLoading) {
      await Future.delayed(const Duration(milliseconds: 100));
      if (!mounted) return;
    }
    
    Logger.auth('Carga completada - Autenticado: ${authProvider.isAuthenticated}, Email verificado: ${authProvider.isEmailVerified}');
    
    if (authProvider.isAuthenticated) {
      // Verificar si el email está verificado O si tiene Google vinculado (ya verificado)
      final hasGoogleLinked = authProvider.user?.providerData
          .any((provider) => provider.providerId == 'google.com') ?? false;
      
      if (authProvider.isEmailVerified || hasGoogleLinked) {
        // Intentar restaurar la última ruta
        final lastRoute = await RouteService.getLastRoute();
        final savedRoute = lastRoute['route'];
        final savedTeamId = lastRoute['teamId'];
        
        Logger.debug('Ruta guardada: $savedRoute, Team: $savedTeamId', 'ROUTE');
        
        // Si hay un equipo guardado, intentar restaurarlo
        if (savedTeamId != null && savedRoute != null && RouteService.requiresTeam(savedRoute)) {
          Logger.debug('Intentando restaurar equipo: $savedTeamId', 'ROUTE');
          await teamProvider.loadTeamById(savedTeamId);
          
          if (teamProvider.currentTeam != null) {
            Logger.debug('Equipo restaurado, navegando a: $savedRoute', 'ROUTE');
            navigator.pushReplacement(
              MaterialPageRoute(builder: (_) => const HomeScreen()),
            );
            return;
          }
        }
        
        // Si no se puede restaurar, ir a selección de equipos
        Logger.debug('Navegando a TeamSelectionScreen', 'AUTH');
        navigator.pushReplacement(
          MaterialPageRoute(builder: (_) => const TeamSelectionScreen()),
        );
      } else {
        Logger.debug('Navegando a EmailVerificationScreen', 'AUTH');
        navigator.pushReplacement(
          MaterialPageRoute(builder: (_) => const EmailVerificationScreen()),
        );
      }
    } else {
      Logger.debug('Navegando a AuthScreen', 'AUTH');
      navigator.pushReplacement(
        MaterialPageRoute(builder: (_) => const AuthScreen()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Image.asset(
              'assets/logo.png',
              height: 120,
              fit: BoxFit.contain,
              errorBuilder: (context, error, stackTrace) => Icon(
                Icons.sports_soccer,
                size: 100,
                color: Theme.of(context).primaryColor,
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'MuniPay',
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 48),
            const CircularProgressIndicator(),
          ],
        ),
      ),
    );
  }
}
