import 'dart:io';
import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:image_picker/image_picker.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import '../utils/logger.dart';

class TeamPhotoService {
  final FirebaseStorage _storage = FirebaseStorage.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final ImagePicker _picker = ImagePicker();

  /// Seleccionar imagen desde galería
  Future<XFile?> pickImageFromGallery() async {
    try {
      Logger.info('📸 Seleccionando imagen desde galería...', 'TEAM_PHOTO');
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
  Future<XFile?> pickImageFromCamera() async {
    try {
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

  /// Validar imagen (tamaño y extensión)
  Future<String?> validateImage(XFile image) async {
    try {
      // Validar extensión
      final extension = image.path.split('.').last.toLowerCase();
      if (!['jpg', 'jpeg', 'png', 'webp'].contains(extension)) {
        return 'Solo se permiten imágenes JPG, PNG o WEBP';
      }

      // Validar tamaño (máx 2 MB)
      final bytes = await image.readAsBytes();
      final sizeInMB = bytes.length / (1024 * 1024);
      
      Logger.info('📏 Tamaño de imagen: ${sizeInMB.toStringAsFixed(2)} MB', 'TEAM_PHOTO');
      
      if (sizeInMB > 2) {
        return 'La imagen debe ser menor a 2 MB (actual: ${sizeInMB.toStringAsFixed(1)} MB)';
      }

      return null; // Validación exitosa
    } catch (e) {
      Logger.error('Error al validar imagen', error: e, tag: 'TEAM_PHOTO');
      return 'Error al validar la imagen';
    }
  }

  /// Comprimir imagen antes de subir
  Future<Uint8List> compressImage(XFile image) async {
    try {
      Logger.info('🗜️ Comprimiendo imagen...', 'TEAM_PHOTO');
      
      final bytes = await image.readAsBytes();
      
      // Si es web, usar bytes directamente
      if (kIsWeb) {
        final result = await FlutterImageCompress.compressWithList(
          bytes,
          minWidth: 512,
          minHeight: 512,
          quality: 85,
          format: CompressFormat.jpeg,
        );
        Logger.info('✅ Imagen comprimida: ${result.length / 1024} KB', 'TEAM_PHOTO');
        return result;
      } else {
        // Para móvil, usar archivo
        final result = await FlutterImageCompress.compressWithFile(
          image.path,
          minWidth: 512,
          minHeight: 512,
          quality: 85,
          format: CompressFormat.jpeg,
        );
        
        if (result == null) {
          throw Exception('Error al comprimir imagen');
        }
        
        Logger.info('✅ Imagen comprimida: ${result.length / 1024} KB', 'TEAM_PHOTO');
        return result;
      }
    } catch (e) {
      Logger.error('Error al comprimir imagen', error: e, tag: 'TEAM_PHOTO');
      rethrow;
    }
  }

  /// Subir foto del equipo a Firebase Storage
  Future<Map<String, String>> uploadTeamPhoto(String teamId, XFile image) async {
    try {
      Logger.info('⬆️ Subiendo foto del equipo $teamId...', 'TEAM_PHOTO');

      // Comprimir imagen
      final compressedBytes = await compressImage(image);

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

  /// Actualizar foto del equipo (subir nueva y eliminar anterior)
  Future<void> updateTeamPhoto(String teamId, XFile image) async {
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
