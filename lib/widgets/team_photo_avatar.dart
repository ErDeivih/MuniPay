import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:cached_network_image/cached_network_image.dart';

/// Widget para mostrar la foto de un equipo con placeholder
class TeamPhotoAvatar extends StatelessWidget {
  final String? photoUrl;
  final double radius;
  final IconData defaultIcon;

  const TeamPhotoAvatar({
    super.key,
    this.photoUrl,
    this.radius = 40,
    this.defaultIcon = Icons.groups,
  });

  @override
  Widget build(BuildContext context) {
    // STORAGE DESHABILITADO: Mostrar siempre placeholder
    // Para habilitar fotos, descomentar el bloque if y comentar el return directo
    
    // return _buildPlaceholder(context); // <- Descomentar para deshabilitar fotos
    
    if (photoUrl != null && photoUrl!.isNotEmpty) {
      if (kIsWeb) {
        // En web usar Image.network directamente
        return CircleAvatar(
          radius: radius,
          backgroundColor: Colors.grey[200],
          backgroundImage: NetworkImage(photoUrl!),
          onBackgroundImageError: (exception, stackTrace) {
            // Error manejado con el placeholder
          },
        );
      } else {
        // En móvil usar CachedNetworkImage
        return CircleAvatar(
          radius: radius,
          backgroundColor: Colors.grey[200],
          backgroundImage: CachedNetworkImageProvider(photoUrl!),
          child: CachedNetworkImage(
            imageUrl: photoUrl!,
            imageBuilder: (context, imageProvider) => Container(),
            placeholder: (context, url) => CircularProgressIndicator(
              strokeWidth: 2,
              valueColor: AlwaysStoppedAnimation<Color>(
                Theme.of(context).primaryColor,
              ),
            ),
            errorWidget: (context, url, error) => Icon(
              defaultIcon,
              size: radius,
              color: Colors.grey[400],
            ),
          ),
        );
      }
    } else {
      // Sin foto: mostrar icono por defecto
      return CircleAvatar(
        radius: radius,
        backgroundColor: Theme.of(context).primaryColor.withValues(alpha: 0.1),
        child: Icon(
          defaultIcon,
          size: radius,
          color: Theme.of(context).primaryColor,
        ),
      );
    }
  }
}

/// Widget para mostrar la foto del equipo con opción de editar
class TeamPhotoEditable extends StatelessWidget {
  final String? photoUrl;
  final VoidCallback onTap;
  final double size;

  const TeamPhotoEditable({
    super.key,
    this.photoUrl,
    required this.onTap,
    this.size = 120,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Stack(
        children: [
          Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.grey[200],
              border: Border.all(
                color: Theme.of(context).primaryColor.withValues(alpha: 0.3),
                width: 3,
              ),
            ),
            child: photoUrl != null && photoUrl!.isNotEmpty
                ? ClipOval(
                    child: kIsWeb
                        ? Image.network(
                            photoUrl!,
                            fit: BoxFit.cover,
                            loadingBuilder: (context, child, loadingProgress) {
                              if (loadingProgress == null) return child;
                              return Center(
                                child: CircularProgressIndicator(
                                  strokeWidth: 3,
                                  value: loadingProgress.expectedTotalBytes != null
                                      ? loadingProgress.cumulativeBytesLoaded /
                                          loadingProgress.expectedTotalBytes!
                                      : null,
                                ),
                              );
                            },
                            errorBuilder: (context, error, stackTrace) => Icon(
                              Icons.groups,
                              size: size * 0.5,
                              color: Colors.grey[400],
                            ),
                          )
                        : CachedNetworkImage(
                            imageUrl: photoUrl!,
                            fit: BoxFit.cover,
                            placeholder: (context, url) => const Center(
                              child: CircularProgressIndicator(
                                strokeWidth: 3,
                              ),
                            ),
                            errorWidget: (context, url, error) => Icon(
                              Icons.groups,
                              size: size * 0.5,
                              color: Colors.grey[400],
                            ),
                          ),
                  )
                : Icon(
                    Icons.groups,
                    size: size * 0.5,
                    color: Colors.grey[400],
                  ),
          ),
          Positioned(
            bottom: 0,
            right: 0,
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Theme.of(context).primaryColor,
                shape: BoxShape.circle,
                border: Border.all(
                  color: Colors.white,
                  width: 3,
                ),
              ),
              child: const Icon(
                Icons.camera_alt,
                size: 20,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
