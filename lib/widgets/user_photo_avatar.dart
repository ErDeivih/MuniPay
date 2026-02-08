import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';

/// Widget para mostrar la foto de perfil de un usuario (Google u otra fuente)
class UserPhotoAvatar extends StatelessWidget {
  final String? photoURL;
  final double radius;
  final IconData defaultIcon;

  const UserPhotoAvatar({
    super.key,
    this.photoURL,
    this.radius = 20,
    this.defaultIcon = Icons.person,
  });

  @override
  Widget build(BuildContext context) {
    // Si hay foto, mostrarla con cache
    if (photoURL != null && photoURL!.isNotEmpty) {
      return CircleAvatar(
        radius: radius,
        backgroundImage: CachedNetworkImageProvider(photoURL!),
        backgroundColor: Colors.grey[300],
        onBackgroundImageError: (exception, stackTrace) {
          // Si falla la carga, mostrar el icono por defecto
          debugPrint('Error loading user photo: $exception');
        },
      );
    }

    // Si no hay foto, mostrar icono por defecto
    return CircleAvatar(
      radius: radius,
      backgroundColor: Theme.of(context).colorScheme.primaryContainer,
      child: Icon(
        defaultIcon,
        size: radius * 0.9,
        color: Theme.of(context).colorScheme.onPrimaryContainer,
      ),
    );
  }
}
