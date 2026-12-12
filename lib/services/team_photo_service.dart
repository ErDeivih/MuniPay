import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:image_picker/image_picker.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:image/image.dart' as img;
import '../utils/logger.dart';

class TeamPhotoService {
  final FirebaseStorage _storage = FirebaseStorage.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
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

  /// Subir foto del equipo a Firebase Storage - compatible con web y móvil
  Future<Map<String, String>> uploadTeamPhoto(String teamId, dynamic image) async {
    try {
      Logger.info('⬆️ Subiendo foto del equipo $teamId...', 'TEAM_PHOTO');

      // Comprimir imagen
      final compressedBytes = await compressImage(image);
      
      // Validar tamaño DESPUÉS de comprimir
      final sizeInMB = compressedBytes.length / (1024 * 1024);
      Logger.info('📏 Tamaño después de comprimir: ${sizeInMB.toStringAsFixed(2)} MB', 'TEAM_PHOTO');
      
      if (sizeInMB > 2) {
        throw Exception('La imagen comprimida aún es muy grande (${sizeInMB.toStringAsFixed(1)} MB). Intenta con una imagen más pequeña.');
      }

      // Generar nombre de archivo único
      final extension = 'jpg'; // Siempre JPEG después de compresión
      final fileName = '${teamId}_photo.$extension';
      final path = 'team-photos/$fileName';

      // Subir a Storage
      final ref = _storage.ref().child(path);
      final uploadTask = ref.putData(
        compressedBytes,
        SettableMetadata(contentType: 'image/jpeg'),
      );

      // Esperar a que termine la subida
      final snapshot = await uploadTask;
      final downloadUrl = await snapshot.ref.getDownloadURL();

      Logger.info('✅ Foto subida correctamente', 'TEAM_PHOTO');
      Logger.info('   URL: $downloadUrl', 'TEAM_PHOTO');
      Logger.info('   Path: $path', 'TEAM_PHOTO');

      return {
        'url': downloadUrl,
        'path': path,
      };
    } catch (e) {
      Logger.error('Error al subir foto', error: e, tag: 'TEAM_PHOTO');
      rethrow;
    }
  }

  /// Actualizar foto del equipo (subir nueva y eliminar anterior) - compatible con web y móvil
  Future<void> updateTeamPhoto(String teamId, dynamic image) async {
    try {
      Logger.info('🔄 Actualizando foto del equipo $teamId...', 'TEAM_PHOTO');

      // Obtener equipo actual
      final teamDoc = await _firestore.collection('teams').doc(teamId).get();
      if (!teamDoc.exists) {
        throw Exception('Equipo no encontrado');
      }

      final teamData = teamDoc.data()!;
      final oldPhotoPath = teamData['photoPath'] as String?;

      // Subir nueva foto
      final photoData = await uploadTeamPhoto(teamId, image);

      // Actualizar Firestore
      await _firestore.collection('teams').doc(teamId).update({
        'photoUrl': photoData['url'],
        'photoPath': photoData['path'],
      });

      Logger.info('✅ Firestore actualizado con nueva foto', 'TEAM_PHOTO');

      // Eliminar foto anterior si existía
      if (oldPhotoPath != null && oldPhotoPath.isNotEmpty) {
        try {
          await _storage.ref().child(oldPhotoPath).delete();
          Logger.info('🗑️ Foto anterior eliminada: $oldPhotoPath', 'TEAM_PHOTO');
        } catch (e) {
          Logger.warning('No se pudo eliminar foto anterior: $e', 'TEAM_PHOTO');
          // No lanzar error, la nueva foto ya está guardada
        }
      }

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

      // Obtener equipo actual
      final teamDoc = await _firestore.collection('teams').doc(teamId).get();
      if (!teamDoc.exists) {
        throw Exception('Equipo no encontrado');
      }

      final teamData = teamDoc.data()!;
      final photoPath = teamData['photoPath'] as String?;

      if (photoPath == null || photoPath.isEmpty) {
        Logger.info('⚠️ El equipo no tiene foto para eliminar', 'TEAM_PHOTO');
        return;
      }

      // Eliminar de Storage
      try {
        await _storage.ref().child(photoPath).delete();
        Logger.info('✅ Foto eliminada de Storage: $photoPath', 'TEAM_PHOTO');
      } catch (e) {
        Logger.warning('Error al eliminar de Storage: $e', 'TEAM_PHOTO');
        // Continuar para limpiar Firestore de todas formas
      }

      // Actualizar Firestore
      await _firestore.collection('teams').doc(teamId).update({
        'photoUrl': FieldValue.delete(),
        'photoPath': FieldValue.delete(),
      });

      Logger.info('✅ Foto del equipo eliminada correctamente', 'TEAM_PHOTO');
    } catch (e) {
      Logger.error('Error al eliminar foto del equipo', error: e, tag: 'TEAM_PHOTO');
      rethrow;
    }
  }

  /// Verificar si el usuario es admin del equipo
  Future<bool> isTeamAdmin(String teamId, String userId) async {
    try {
      final snapshot = await _firestore
          .collection('teamMembers')
          .where('teamId', isEqualTo: teamId)
          .where('userId', isEqualTo: userId)
          .limit(1)
          .get();

      if (snapshot.docs.isEmpty) {
        return false;
      }

      final memberData = snapshot.docs.first.data();
      return memberData['rol'] == 'admin';
    } catch (e) {
      Logger.error('Error al verificar permisos', error: e, tag: 'TEAM_PHOTO');
      return false;
    }
  }
}
