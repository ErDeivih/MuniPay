import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

/// Maneja errores de forma centralizada y proporciona mensajes amigables
class ErrorHandler {
  /// Obtiene mensaje de error amigable para errores de Firebase Auth
  static String getFirebaseAuthErrorMessage(FirebaseAuthException e) {
    switch (e.code) {
      case 'user-not-found':
        return 'No existe un usuario con este correo electrónico';
      
      case 'wrong-password':
        return 'Contraseña incorrecta';
      
      case 'email-already-in-use':
        return 'Este correo electrónico ya está registrado';
      
      case 'weak-password':
        return 'La contraseña es muy débil. Usa al menos 6 caracteres';
      
      case 'invalid-email':
        return 'El correo electrónico no es válido';
      
      case 'user-disabled':
        return 'Esta cuenta ha sido deshabilitada';
      
      case 'operation-not-allowed':
        return 'Esta operación no está permitida';
      
      case 'invalid-credential':
        return 'Las credenciales proporcionadas son inválidas';
      
      case 'too-many-requests':
        return 'Demasiados intentos. Intenta más tarde';
      
      case 'network-request-failed':
        return 'Error de conexión. Verifica tu internet';
      
      case 'requires-recent-login':
        return 'Por seguridad, debes volver a iniciar sesión';
      
      default:
        return 'Error de autenticación: ${e.message ?? 'Desconocido'}';
    }
  }
  
  /// Obtiene mensaje de error amigable para errores de Firestore
  static String getFirestoreErrorMessage(FirebaseException e) {
    switch (e.code) {
      case 'permission-denied':
        return 'No tienes permisos para realizar esta acción';
      
      case 'not-found':
        return 'El documento solicitado no existe';
      
      case 'already-exists':
        return 'Este registro ya existe';
      
      case 'resource-exhausted':
        return 'Se ha excedido el límite de solicitudes';
      
      case 'failed-precondition':
        return 'No se cumplen las condiciones necesarias';
      
      case 'aborted':
        return 'La operación fue cancelada. Intenta nuevamente';
      
      case 'out-of-range':
        return 'El valor proporcionado está fuera de rango';
      
      case 'unimplemented':
        return 'Esta funcionalidad aún no está disponible';
      
      case 'internal':
        return 'Error interno del servidor. Intenta más tarde';
      
      case 'unavailable':
        return 'El servicio no está disponible. Intenta más tarde';
      
      case 'data-loss':
        return 'Se perdieron datos. Contacta al soporte';
      
      case 'unauthenticated':
        return 'Debes iniciar sesión para continuar';
      
      case 'deadline-exceeded':
        return 'La operación tardó demasiado. Intenta nuevamente';
      
      case 'cancelled':
        return 'La operación fue cancelada';
      
      default:
        return 'Error de base de datos: ${e.message ?? 'Desconocido'}';
    }
  }
  
  /// Muestra un SnackBar de error con el mensaje
  static void showErrorSnackbar(
    BuildContext context, 
    String message, {
    Duration duration = const Duration(seconds: 4),
  }) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.error_outline, color: Colors.white),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(fontSize: 14),
              ),
            ),
          ],
        ),
        backgroundColor: Colors.red.shade700,
        behavior: SnackBarBehavior.floating,
        duration: duration,
        action: SnackBarAction(
          label: 'OK',
          textColor: Colors.white,
          onPressed: () {
            ScaffoldMessenger.of(context).hideCurrentSnackBar();
          },
        ),
      ),
    );
  }
  
  /// Muestra un SnackBar de éxito
  static void showSuccessSnackbar(
    BuildContext context, 
    String message, {
    Duration duration = const Duration(seconds: 3),
  }) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.check_circle_outline, color: Colors.white),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(fontSize: 14),
              ),
            ),
          ],
        ),
        backgroundColor: Colors.green.shade700,
        behavior: SnackBarBehavior.floating,
        duration: duration,
      ),
    );
  }
  
  /// Muestra un SnackBar de advertencia
  static void showWarningSnackbar(
    BuildContext context, 
    String message, {
    Duration duration = const Duration(seconds: 3),
  }) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.warning_amber_outlined, color: Colors.white),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(fontSize: 14),
              ),
            ),
          ],
        ),
        backgroundColor: Colors.orange.shade700,
        behavior: SnackBarBehavior.floating,
        duration: duration,
      ),
    );
  }
  
  /// Muestra un diálogo de error
  static Future<void> showErrorDialog(
    BuildContext context,
    String title,
    String message, {
    String buttonText = 'Entendido',
  }) {
    return showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            Icon(Icons.error_outline, color: Colors.red.shade700),
            const SizedBox(width: 12),
            Text(title),
          ],
        ),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(buttonText),
          ),
        ],
      ),
    );
  }
  
  /// Maneja un error general y muestra el mensaje apropiado
  static void handleError(
    BuildContext context,
    dynamic error, {
    String? customMessage,
    bool showDialog = false,
  }) {
    String message = customMessage ?? 'Ocurrió un error inesperado';
    
    if (error is FirebaseAuthException) {
      message = getFirebaseAuthErrorMessage(error);
    } else if (error is FirebaseException) {
      message = getFirestoreErrorMessage(error);
    } else if (error is Exception) {
      message = error.toString().replaceFirst('Exception: ', '');
    }
    
    if (showDialog) {
      showErrorDialog(context, 'Error', message);
    } else {
      showErrorSnackbar(context, message);
    }
  }
}
