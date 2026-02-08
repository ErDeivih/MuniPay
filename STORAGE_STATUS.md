# Estado de Firebase Storage

## ✅ Storage Configurado Correctamente

### Reglas Desplegadas
```bash
firebase deploy --only storage
# ✅ storage: released rules storage.rules to firebase.storage
```

### Bucket Predeterminado
- **Nombre**: `multas-c2fed.appspot.com`
- **Ubicación**: us-central1 (US)
- **Estado**: Activo

### Verificar el Bucket

**Opción 1: Firebase Console**
1. Ir a: https://console.firebase.google.com/project/multas-c2fed/storage
2. Deberías ver el bucket predeterminado
3. Si no aparece, hacer clic en "Get Started"

**Opción 2: Subir una foto de prueba desde la app**
1. Abrir la app web: https://multas-c2fed.web.app
2. Login como admin
3. Ir a Configuración (⚙️)
4. Sección "Foto del Equipo"
5. Subir una imagen
6. La imagen debería aparecer en Storage > Files > team-photos/

### Reglas de Seguridad Actuales

```javascript
service firebase.storage {
  match /b/{bucket}/o {
    // Fotos de equipos
    match /team-photos/{allPaths=**} {
      // Lectura pública (todos pueden ver las fotos)
      allow read: if true;
      
      // Escritura solo para usuarios autenticados con imagen válida
      allow write: if request.auth != null && 
                      isValidImage(request.resource);
    }
    
    // Validación de imagen
    function isValidImage(resource) {
      return resource != null &&
             resource.size < 2 * 1024 * 1024 && // Máximo 2 MB
             resource.contentType.matches('image/(jpeg|png|webp)');
    }
  }
}
```

### Límites del Plan Spark (Gratuito)
- **Almacenamiento**: 5 GB
- **Descarga/día**: 1 GB
- **Operaciones de subida**: 20,000/día
- **Operaciones de descarga**: 50,000/día

### Ruta de Fotos
```
team-photos/{teamId}_photo.jpg
```

Ejemplo:
```
team-photos/abc123_photo.jpg
team-photos/xyz789_photo.jpg
```

### Código de Subida (TeamPhotoService)

```dart
// Subir foto del equipo
final storageRef = FirebaseStorage.instance
    .ref()
    .child('team-photos/${teamId}_photo.jpg');
    
await storageRef.putData(compressedBytes);
final downloadUrl = await storageRef.getDownloadURL();

// Guardar en Firestore
await FirebaseFirestore.instance
    .collection('teams')
    .doc(teamId)
    .update({
      'photoUrl': downloadUrl,
      'photoPath': 'team-photos/${teamId}_photo.jpg',
    });
```

### Solución de Problemas

#### No veo el bucket en la consola
1. Verificar que las reglas se desplegaron: `firebase deploy --only storage`
2. Abrir: https://console.firebase.google.com/project/multas-c2fed/storage
3. Si aparece "Get Started", hacer clic (esto crea el bucket predeterminado)
4. Si da error 403, verificar que la cuenta de facturación esté vinculada

#### Error al subir foto
1. **Verificar tamaño**: Máximo 2 MB
2. **Verificar formato**: JPG, PNG, WEBP solamente
3. **Verificar autenticación**: Usuario debe estar logueado
4. **Ver logs**: En la app, se muestran mensajes de error en SnackBar

#### Bucket creado pero vacío
- Normal: El bucket está vacío hasta que se suba la primera foto
- Para probar, sube una foto desde Configuración en la app

### Estado Actual (08/02/2026)
✅ Reglas desplegadas correctamente  
✅ API de Storage habilitada  
✅ Código de subida implementado  
✅ UI de gestión de fotos lista  
⏳ Pendiente: Subir primera foto de prueba  

### Próximos Pasos
1. Abrir la app web o móvil
2. Login como admin de un equipo
3. Ir a Configuración
4. Subir una foto del equipo
5. Verificar que aparece en Storage console
6. Verificar que aparece en la lista de equipos y AppBar
