import 'dart:io';
import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:image_picker/image_picker.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import '../utils/logger.dart';

class TeamPhotoService {
  final FirebaseStorage _storage = FirebaseStorage.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final ImagePicker _picker = ImagePicker();

  /// Seleccionar imagen desde galería (compatible con web y móvil)
  Future<dynamic> pickImageFromGallery() async {
    try {
      Logger.info('📸 Seleccionando imagen desde galería...', 'TEAM_PHOTO');
      
      if (kIsWeb) {
        // En web, usar file_picker con withData para obtener bytes
        final result = await FilePicker.platform.pickFiles(
          type: FileType.image,
          allowMultiple: false,
          withData: true, // Importante: cargar bytes en web
        );
        
        if (result != null && result.files.isNotEmpty) {
          final file = result.files.first;
          if (file.bytes == null) {
            Logger.error('Error: bytes no disponibles', tag: 'TEAM_PHOTO');
            throw Exception('No se pudieron cargar los datos de la imagen');
          }
          Logger.info('✅ Imagen seleccionada (web): ${file.name}', 'TEAM_PHOTO');
          return file;
        } else {
          Logger.info('❌ Selección cancelada', 'TEAM_PHOTO');
          return null;
        }
      } else {
        // En móvil, usar image_picker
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
      }
    } catch (e) {
      Logger.error('Error al seleccionar imagen', error: e, tag: 'TEAM_PHOTO');
      rethrow;
    }
  }

  /// Seleccionar imagen desde cámara (solo móvil)
  Future<XFile?> pickImageFromCamera() async {
    try {
      if (kIsWeb) {
        Logger.warning('Cámara no disponible en web', 'TEAM_PHOTO');
        return null;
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

  /// Validar imagen (tamaño y extensión) - compatible con web y móvil
  Future<String?> validateImage(dynamic image) async {
    try {
      if (image == null) return 'No se seleccionó ninguna imagen';
      
      String fileName;
      int fileSize;
      
      if (kIsWeb && image is PlatformFile) {
        // Web con file_picker
        fileName = image.name;
        fileSize = image.size;
      } else if (image is XFile) {
        // Móvil con image_picker
        fileName = image.path;
        final bytes = await image.readAsBytes();
        fileSize = bytes.length;
      } else {
        return 'Tipo de archivo no soportado';
      }
      
      // Validar extensión
      final extension = fileName.split('.').last.toLowerCase();
      if (!['jpg', 'jpeg', 'png', 'webp'].contains(extension)) {
        return 'Solo se permiten imágenes JPG, PNG o WEBP';
      }

      // Validar tamaño (máx 2 MB)
      final sizeInMB = fileSize / (1024 * 1024);
      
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

  /// Comprimir imagen antes de subir - compatible con web y móvil
  Future<Uint8List> compressImage(dynamic image) async {
    try {
      Logger.info('🗜️ Comprimiendo imagen...', 'TEAM_PHOTO');
      
      Uint8List bytes;
      
      if (kIsWeb && image is PlatformFile) {
        // Web con file_picker
        bytes = image.bytes!;
      } else if (image is XFile) {
        // Móvil con image_picker
        bytes = await image.readAsBytes();
      } else {
        throw Exception('Tipo de archivo no soportado');
      }
      
      // Comprimir usando bytes (funciona en web y móvil)
      final result = await FlutterImageCompress.compressWithList(
        bytes,
        minWidth: 512,
        minHeight: 512,
        quality: 85,
        format: CompressFormat.jpeg,
      );
      
      Logger.info('✅ Imagen comprimida: ${result.length / 1024} KB', 'TEAM_PHOTO');
      return result;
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
