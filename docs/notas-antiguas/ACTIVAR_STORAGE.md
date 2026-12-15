# 🔧 ACTIVAR FIREBASE STORAGE - INSTRUCCIONES

## ⚠️ PASO OBLIGATORIO ANTES DE USAR FOTOS DE EQUIPO

Firebase Storage NO está activado en el proyecto. Debes activarlo manualmente en la consola de Firebase.

---

## 📋 PASOS PARA ACTIVAR FIREBASE STORAGE

### 1. Abrir Firebase Console
Ve a: https://console.firebase.google.com/project/multas-c2fed/storage

### 2. Hacer clic en "Get Started" (Comenzar)
- Aparecerá un modal de configuración
- Seleccionar modo: **"Production mode"** (Modo producción)
- Hacer clic en "Next" (Siguiente)

### 3. Seleccionar ubicación
- **Recomendado:** `europe-west1` (Bélgica) - más cercano a España
- Alternativas: `us-central1` (Iowa), `asia-northeast1` (Tokio)
- Hacer clic en "Done" (Finalizar)

### 4. Esperar a que se active (30-60 segundos)
Firebase creará el bucket de Storage automáticamente.

### 5. Desplegar reglas de seguridad
Una vez activado Storage, ejecutar en terminal:

```powershell
cd e:\pruebasprogramacion\multas2\flutter_multas
firebase deploy --only storage
```

Deberías ver:
```
✓  storage: released rules storage.rules to firebase.storage/multas-c2fed.appspot.com
✓  Deploy complete!
```

---

## ✅ VERIFICACIÓN

### Comprobar que Storage está activo:
1. Ir a: https://console.firebase.google.com/project/multas-c2fed/storage
2. Deberías ver el bucket: `gs://multas-c2fed.appspot.com`
3. Carpeta "Files" vacía (se llenará cuando admins suban fotos)

### Comprobar reglas desplegadas:
En la pestaña "Rules" deberías ver:
```javascript
rules_version = '2';
service firebase.storage {
  match /b/{bucket}/o {
    match /team-photos/{teamId}_{fileName} {
      allow read: if true;
      allow write: if request.auth != null && 
                      isTeamAdmin(teamId, request.auth.uid) &&
                      isValidImage(request.resource);
    }
    ...
  }
}
```

---

## 🎯 FUNCIONALIDAD LISTA PARA USAR

Una vez activado y desplegadas las reglas, los administradores podrán:

### En la App Web (https://multas-c2fed.web.app)
1. Iniciar sesión como admin
2. Ir a Configuración (⚙️)
3. Ver sección "Foto del Equipo"
4. Tocar la foto → "Elegir de galería"
5. Seleccionar imagen (máx 2 MB)
6. Foto se comprime y sube automáticamente
7. Aparece en lista de equipos y página de inicio

### En la App Android (MuniPay-v1.1.0.apk)
1. Instalar APK
2. Iniciar sesión como admin
3. Ir a Configuración
4. Ver sección "Foto del Equipo"
5. Tocar foto → "Elegir de galería" o "Tomar foto"
6. Seleccionar/capturar imagen
7. Foto se sube automáticamente

---

## 🔒 SEGURIDAD

### Reglas implementadas:
- ✅ **Lectura (read):** Cualquiera puede ver las fotos (público)
- ✅ **Escritura (write):** Solo admins del equipo pueden subir/cambiar/eliminar
- ✅ **Validación:** Solo imágenes JPG, PNG, WEBP
- ✅ **Tamaño máximo:** 2 MB por imagen
- ✅ **Compresión automática:** Reduce a 512×512 px antes de subir

### Estructura en Storage:
```
gs://multas-c2fed.appspot.com/
  └── team-photos/
      ├── {teamId1}_photo.jpg
      ├── {teamId2}_photo.jpg
      └── ...
```

---

## 📊 USO ESTIMADO (Plan Gratuito)

### Límites del plan Spark:
- **Almacenamiento:** 5 GB
- **Transferencia:** 1 GB/día
- **Operaciones lectura:** 50,000/día
- **Operaciones escritura:** 20,000/día

### Estimación real con 50 equipos:
- **Storage usado:** ~20 MB (50 × 400 KB)
- **% del límite:** 0.4%
- **Escrituras/mes:** ~100 (0.5% del límite diario)
- **Descargas/día:** ~200 MB (20% del límite)

**Conclusión:** Uso mínimo, muy por debajo de los límites ✅

---

## 🐛 SOLUCIÓN DE PROBLEMAS

### Error: "Permission denied"
**Causa:** Reglas de Storage no desplegadas o usuario no es admin
**Solución:** 
1. Verificar que Storage está activo
2. Ejecutar: `firebase deploy --only storage`
3. Verificar que el usuario tiene rol 'admin' en Firestore

### Error: "Image too large"
**Causa:** Imagen supera 2 MB
**Solución:** App muestra mensaje automático. Usuario debe seleccionar otra imagen.

### Error: "Invalid file format"
**Causa:** Archivo no es JPG, PNG o WEBP
**Solución:** App muestra mensaje. Usuario debe seleccionar imagen válida.

### Foto no se actualiza inmediatamente
**Causa:** Caché del navegador/app
**Solución:** Recargar página o cerrar/abrir app. cached_network_image actualiza automáticamente.

---

## 🎨 CARACTERÍSTICAS IMPLEMENTADAS

### UI/UX:
- ✅ Widget `TeamPhotoAvatar` para mostrar fotos
- ✅ Widget `TeamPhotoEditable` con icono de cámara
- ✅ Modal con opciones: Galería / Cámara / Eliminar
- ✅ Preview antes de subir
- ✅ Loading spinner durante subida
- ✅ SnackBar de confirmación
- ✅ Placeholder cuando no hay foto (icono Groups)

### Ubicaciones:
- ✅ **Lista de Equipos:** CircleAvatar pequeño (50px)
- ✅ **Página de Inicio:** Avatar en AppBar (36px)
- ✅ **Configuración:** Foto grande editable (120px) - solo admins

### Optimizaciones:
- ✅ Compresión automática (flutter_image_compress)
- ✅ Resize a 512×512 px
- ✅ Conversión a JPEG con calidad 85%
- ✅ Caché local (cached_network_image)
- ✅ Eliminación de foto anterior al actualizar

---

## 📝 PRÓXIMOS PASOS OPCIONALES

### Mejoras futuras (no urgentes):
- Recorte de imagen antes de subir (crop)
- Versiones thumbnail + full (optimización extra)
- Animación de transición al actualizar foto
- Opción de zoom al tocar foto
- Límite de intentos de subida por usuario

---

## 🚀 ESTADO ACTUAL

- ✅ Código implementado
- ✅ Dependencias instaladas
- ✅ Web compilada y desplegada
- ✅ APK compilado (54.9 MB)
- ⏳ **PENDIENTE:** Activar Storage en Firebase Console
- ⏳ **PENDIENTE:** Desplegar reglas: `firebase deploy --only storage`

**Una vez completes los pasos pendientes, la funcionalidad estará 100% operativa.**
