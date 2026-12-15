import 'dart:typed_data';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:image_picker/image_picker.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:image/image.dart' as img;
import '../utils/logger.dart';
import 'repositorio.dart';

class TeamPhotoService {
  final ImagePicker _picker = ImagePicker();

  /// Seleccionar imagen desde galería (compatible con web y móvil)
  Future<dynamic> pickImageFromGallery() async {
    try {
      Logger.info('📸 Seleccionando imagen desde galería...', 'TEAM_PHOTO');
      
      // image_picker funciona en móvil y en web (XFile)
      final XFile? image = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );
      
      if (image != null) {
        Logger.info('✅ Imagen seleccionada: ${image.name}', 'TEAM_PHOTO');
      } else {
        Logger.info('❌ Selección cancelada', 'TEAM_PHOTO');
      }
      
      return image;
    } catch (e) {
      Logger.error('Error al seleccionar imagen', error: e, tag: 'TEAM_PHOTO');
      rethrow;
    }
  }

  /// Seleccionar imagen desde cámara
  Future<dynamic> pickImageFromCamera() async {
    try {
      if (kIsWeb) {
        Logger.warning('Cámara no disponible en web, usando galería', 'TEAM_PHOTO');
        // En web, redirigir a galería
        return await pickImageFromGallery();
      }
      
      Logger.info('📷 Tomando foto con cámara...', 'TEAM_PHOTO');
      final XFile? image = await _picker.pickImage(
        source: ImageSource.camera,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );
      
      if (image != null) {
        Logger.info('✅ Foto tomada: ${image.name}', 'TEAM_PHOTO');
      } else {
        Logger.info('❌ Captura cancelada', 'TEAM_PHOTO');
      }
      
      return image;
    } catch (e) {
      Logger.error('Error al tomar foto', error: e, tag: 'TEAM_PHOTO');
      rethrow;
    }
  }

  /// Validar imagen (solo extensión) - compatible con web y móvil
  /// El tamaño se valida después de comprimir
  Future<String?> validateImage(dynamic image) async {
    try {
      if (image == null) return 'No se seleccionó ninguna imagen';
      
      String fileName;
      
      if (image is XFile) {
        // image_picker (móvil y web); en web path es una URL blob, así que se usa name
        fileName = image.name;
      } else {
        return 'Tipo de archivo no soportado';
      }
      
      // Validar extensión
      final extension = fileName.split('.').last.toLowerCase();
      if (!['jpg', 'jpeg', 'png', 'webp'].contains(extension)) {
        return 'Solo se permiten imágenes JPG, PNG o WEBP';
      }

      return null; // Validación exitosa
    } catch (e) {
      Logger.error('Error al validar imagen', error: e, tag: 'TEAM_PHOTO');
      return 'Error al validar la imagen';
    }
  }

  /// Comprimir imagen antes de subir - compatible con web y móvil
  Future<Uint8List> compressImage(dynamic image) async {
    try {
      Logger.info('🗜️ Comprimiendo imagen...', 'TEAM_PHOTO');
      
      Uint8List bytes;
      
      if (image is XFile) {
        // image_picker (móvil y web)
        bytes = await image.readAsBytes();
      } else {
        throw Exception('Tipo de archivo no soportado');
      }
      
      if (kIsWeb) {
        // En web, usar el paquete 'image' porque FlutterImageCompress no funciona
        final originalImage = img.decodeImage(bytes);
        if (originalImage == null) {
          throw Exception('No se pudo decodificar la imagen');
        }
        
        // Redimensionar si es muy grande (máx 512x512)
        img.Image resized;
        if (originalImage.width > 512 || originalImage.height > 512) {
          resized = img.copyResize(
            originalImage,
            width: originalImage.width > originalImage.height ? 512 : null,
            height: originalImage.height >= originalImage.width ? 512 : null,
          );
        } else {
          resized = originalImage;
        }
        
        // Codificar como JPEG con calidad 85
        final compressed = img.encodeJpg(resized, quality: 85);
        Logger.info('✅ Imagen comprimida (web): ${compressed.length / 1024} KB', 'TEAM_PHOTO');
        return Uint8List.fromList(compressed);
      } else {
        // En móvil, usar FlutterImageCompress
        final result = await FlutterImageCompress.compressWithList(
          bytes,
          minWidth: 512,
          minHeight: 512,
          quality: 85,
          format: CompressFormat.jpeg,
        );
        Logger.info('✅ Imagen comprimida (móvil): ${result.length / 1024} KB', 'TEAM_PHOTO');
        return result;
      }
    } catch (e) {
      Logger.error('Error al comprimir imagen', error: e, tag: 'TEAM_PHOTO');
      rethrow;
    }
  }

  /// Subir foto del equipo al almacenamiento local del servidor
  Future<Map<String, String>> uploadTeamPhoto(String teamId, dynamic image) async {
    try {
      Logger.info('⬆️ Subiendo foto del equipo $teamId...', 'TEAM_PHOTO');

      final compressedBytes = await compressImage(image);
      final sizeInMB = compressedBytes.length / (1024 * 1024);
      Logger.info('📏 Tamaño después de comprimir: ${sizeInMB.toStringAsFixed(2)} MB', 'TEAM_PHOTO');

      if (sizeInMB > 2) {
        throw Exception('La imagen comprimida aún es muy grande (${sizeInMB.toStringAsFixed(1)} MB). Intenta con una imagen más pequeña.');
      }

      final photoData = await repositorio.uploadTeamPhoto(
        teamId,
        Uint8List.fromList(compressedBytes),
        contentType: 'image/jpeg',
      );
      Logger.info('✅ Foto subida correctamente', 'TEAM_PHOTO');
      return photoData;
    } catch (e) {
      Logger.error('Error al subir foto', error: e, tag: 'TEAM_PHOTO');
      rethrow;
    }
  }

  /// Actualizar foto del equipo (el servidor sustituye la anterior en disco)
  Future<void> updateTeamPhoto(String teamId, dynamic image) async {
    try {
      Logger.info('🔄 Actualizando foto del equipo $teamId...', 'TEAM_PHOTO');
      await uploadTeamPhoto(teamId, image);
      Logger.info('✅ Foto del equipo actualizada correctamente', 'TEAM_PHOTO');
    } catch (e) {
      Logger.error('Error al actualizar foto del equipo', error: e, tag: 'TEAM_PHOTO');
      rethrow;
    }
  }

  /// Eliminar foto del equipo
  Future<void> deleteTeamPhoto(String teamId) async {
    try {
      Logger.info('🗑️ Eliminando foto del equipo $teamId...', 'TEAM_PHOTO');
      await repositorio.deleteTeamPhoto(teamId);
      Logger.info('✅ Foto del equipo eliminada correctamente', 'TEAM_PHOTO');
    } catch (e) {
      Logger.error('Error al eliminar foto del equipo', error: e, tag: 'TEAM_PHOTO');
      rethrow;
    }
  }

  /// Verificar si el usuario es admin del equipo
  Future<bool> isTeamAdmin(String teamId, String userId) async {
    try {
      return await repositorio.getUserRole(teamId, userId) == 'admin';
    } catch (e) {
      Logger.error('Error al verificar permisos', error: e, tag: 'TEAM_PHOTO');
      return false;
    }
  }
}
