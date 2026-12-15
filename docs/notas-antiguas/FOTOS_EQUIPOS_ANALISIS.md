# Análisis: Fotos de Perfil para Equipos

## ✅ VIABILIDAD EN PLAN GRATUITO FIREBASE

### Firebase Storage - Spark Plan (Gratuito)
- **Almacenamiento:** 5 GB totales
- **Transferencia:** 1 GB/día de descarga
- **Operaciones:** 50,000 lecturas/día, 20,000 escrituras/día

### Estimación de Uso
Con fotos optimizadas de ~300-500 KB por equipo:
- **Capacidad:** ~10,000-16,000 fotos en 5GB
- **Descarga diaria:** ~2,000-3,300 fotos/día (1GB)
- **Viable para:** Cientos de equipos sin problema ✅

### Conclusión
**SÍ ES COMPLETAMENTE VIABLE** para el plan gratuito. La app no alcanzará estos límites.

---

## 🏗️ ARQUITECTURA DE LA SOLUCIÓN

### 1. Modelo de Datos (Firestore)

**Colección `teams`** - Agregar campo:
```dart
class Team {
  final String id;
  final String name;
  final String? photoUrl;  // ← NUEVO: URL de Firebase Storage
  final String? photoPath; // ← NUEVO: Path en Storage (para eliminar)
  // ... campos existentes
}
```

**Estructura en Storage:**
```
gs://multas-c2fed.appspot.com/
  └── team-photos/
      ├── {teamId}_photo.jpg
      ├── {teamId}_photo.png
      └── ...
```

---

### 2. Servicio de Gestión de Imágenes

**`lib/services/team_photo_service.dart`** - NUEVO

**Funcionalidades:**
- ✅ Subir foto (con validación)
- ✅ Actualizar foto existente
- ✅ Eliminar foto
- ✅ Validar extensión (jpg, jpeg, png, webp)
- ✅ Validar tamaño máximo (2 MB)
- ✅ Comprimir imagen antes de subir (reducir peso)
- ✅ Generar nombre único por equipo

**Flujo de Subida:**
```
1. Usuario selecciona imagen (ImagePicker)
2. Validar extensión (.jpg, .png, .webp)
3. Validar tamaño (< 2 MB)
4. Comprimir imagen (flutter_image_compress)
5. Eliminar foto anterior si existe
6. Subir a Storage: team-photos/{teamId}_photo.{ext}
7. Obtener URL de descarga
8. Actualizar Firestore: teams/{teamId}/photoUrl
```

---

### 3. Reglas de Seguridad Firebase Storage

**`storage.rules`** - NUEVO archivo

```javascript
rules_version = '2';
service firebase.storage {
  match /b/{bucket}/o {
    // Fotos de equipos: solo admins del equipo pueden subir/eliminar
    match /team-photos/{teamId}_{fileName} {
      allow read: if true; // Todos pueden ver
      allow write: if request.auth != null && 
                      isTeamAdmin(teamId, request.auth.uid) &&
                      isValidImage(request.resource);
    }
    
    // Función helper: verificar si es admin
    function isTeamAdmin(teamId, userId) {
      let teamMember = firestore.get(/databases/(default)/documents/teamMembers/$(userId + '_' + teamId));
      return teamMember.data.rol == 'admin';
    }
    
    // Función helper: validar imagen
    function isValidImage(resource) {
      return resource.size < 2 * 1024 * 1024 && // Máx 2MB
             resource.contentType.matches('image/(jpeg|png|webp)');
    }
  }
}
```

---

### 4. Paquetes Necesarios

**`pubspec.yaml`** - Agregar dependencias:

```yaml
dependencies:
  firebase_storage: ^12.3.4        # Subir/eliminar archivos
  image_picker: ^1.1.2             # Seleccionar imagen (galería/cámara)
  flutter_image_compress: ^2.3.0   # Comprimir antes de subir
  cached_network_image: ^3.4.1     # Cachear imágenes descargadas
```

**Razones:**
- `firebase_storage`: Interactuar con Firebase Storage
- `image_picker`: Seleccionar foto desde galería o cámara
- `flutter_image_compress`: Reducir tamaño ANTES de subir (ahorra storage)
- `cached_network_image`: Evita descargar la misma foto múltiples veces

---

### 5. UI - Ubicaciones de la Foto

#### A) Página "Mis Equipos" (TeamSelectionScreen)
```
┌─────────────────────────────┐
│  [🖼️ FOTO]  Nombre Equipo  │  ← CircleAvatar con foto
│  20 jugadores • 50 multas   │
└─────────────────────────────┘
```

**Componente:** `CircleAvatar` con `CachedNetworkImageProvider`

#### B) Página de Inicio (HomeScreen)
```
┌─────────────────────┐
│ [🖼️]  Equipo Name  │  ← Foto pequeña en AppBar o header
│ Total jugadores: 20  │
└─────────────────────┘
```

#### C) Configuración del Equipo (SettingsScreen) - NUEVO
```
┌─────────────────────────┐
│   [    🖼️ FOTO    ]    │  ← Foto grande centrada
│   [📷 Cambiar Foto]     │  ← Botón solo para admins
│   [🗑️ Eliminar Foto]    │  ← Botón solo para admins
└─────────────────────────┘
```

---

### 6. Validaciones y Restricciones

#### Validación de Archivo
- ✅ **Extensiones permitidas:** `.jpg`, `.jpeg`, `.png`, `.webp`
- ✅ **Tamaño máximo:** 2 MB
- ✅ **Dimensiones recomendadas:** 512x512 px (automático con compresión)
- ❌ **Rechazar:** GIF animados, archivos corruptos, imágenes muy pequeñas

#### Permisos
- ✅ **Ver foto:** Cualquier miembro del equipo
- ✅ **Subir/cambiar:** Solo administradores
- ✅ **Eliminar:** Solo administradores

#### Optimización
- Comprimir a máx 512x512 px antes de subir
- Convertir a JPEG con calidad 85% (balance calidad/peso)
- Cachear localmente para evitar descargas repetidas

---

### 7. Flujo de Usuario (UX)

#### Cambiar Foto del Equipo
```
1. Admin va a Configuración del Equipo
2. Tap en "Cambiar Foto del Equipo" o en la foto actual
3. Opciones:
   - 📷 Tomar foto (cámara)
   - 🖼️ Elegir de galería
   - 🗑️ Eliminar foto (si existe)
4. Selecciona imagen
5. Preview con opción "Guardar" / "Cancelar"
6. Loading durante compresión y subida
7. ✅ "Foto actualizada correctamente"
8. Foto aparece inmediatamente en todas las pantallas
```

#### Eliminación de Foto
```
1. Admin tap en "Eliminar foto"
2. Confirmación: "¿Seguro que quieres eliminar la foto?"
3. Loading durante eliminación
4. ✅ "Foto eliminada"
5. Vuelve al logo por defecto (icono de equipo)
```

---

### 8. Gestión de Errores

#### Errores Comunes
- ❌ **Archivo muy grande:** "La imagen debe ser menor a 2 MB"
- ❌ **Formato inválido:** "Solo se permiten imágenes JPG, PNG o WEBP"
- ❌ **Sin permisos:** "Solo los administradores pueden cambiar la foto"
- ❌ **Error de red:** "Error al subir la foto. Verifica tu conexión"
- ❌ **Storage lleno:** "Error al guardar. Contacta soporte" (muy raro)

#### Estrategia de Recuperación
- Si falla la subida, mantener foto anterior
- Si falla la eliminación de foto anterior, continuar (limpieza manual)
- Rollback en Firestore si falla actualización

---

### 9. Impacto en Costos (Plan Gratuito)

#### Escenario Real
- **50 equipos activos**
- **Cada equipo cambia foto 2 veces/mes**
- **Foto promedio: 400 KB (después de compresión)**

**Cálculos:**
- **Storage usado:** 50 equipos × 400 KB = 20 MB (0.4% del límite)
- **Escrituras/mes:** 50 × 2 = 100 (0.5% del límite)
- **Descargas/día:** ~500 vistas × 400 KB = 200 MB (20% del límite)

**Conclusión:** Uso mínimo, muy por debajo de los límites ✅

---

### 10. Implementación por Fases

#### FASE 1: Configuración Base (30 min)
- ✅ Actualizar modelo `Team` con `photoUrl` y `photoPath`
- ✅ Crear `team_photo_service.dart` con métodos básicos
- ✅ Configurar `storage.rules` en Firebase

#### FASE 2: UI Básica (45 min)
- ✅ Agregar botón "Cambiar Foto" en SettingsScreen
- ✅ Implementar ImagePicker (galería + cámara)
- ✅ Mostrar preview antes de subir
- ✅ Loading states durante subida

#### FASE 3: Mostrar Fotos (30 min)
- ✅ Integrar fotos en TeamSelectionScreen (lista de equipos)
- ✅ Integrar foto en HomeScreen (header)
- ✅ Placeholder por defecto si no hay foto

#### FASE 4: Validación y Optimización (20 min)
- ✅ Validar extensión y tamaño
- ✅ Comprimir imágenes con flutter_image_compress
- ✅ Cachear con cached_network_image

#### FASE 5: Testing y Pulido (15 min)
- ✅ Probar eliminación de fotos
- ✅ Verificar permisos (solo admins)
- ✅ Manejo de errores con SnackBars

**TIEMPO TOTAL ESTIMADO:** ~2.5 horas

---

## 🚀 RECOMENDACIÓN FINAL

**PROCEDER CON LA IMPLEMENTACIÓN** porque:
1. ✅ Totalmente compatible con plan gratuito
2. ✅ Mejora significativa de UX (identificación visual)
3. ✅ Implementación sencilla y probada
4. ✅ Bajo riesgo técnico
5. ✅ No afecta funcionalidad existente

**Beneficios para el usuario:**
- Identificación rápida de equipos en la lista
- Personalización (sentido de pertenencia)
- Aspecto más profesional
- Similar a apps conocidas (WhatsApp, Telegram)

---

## 📝 NOTAS TÉCNICAS

### Alternativa: Photo Storage Path
Si en el futuro quisieras optimizar más:
- Guardar versiones thumbnail (128x128) + full (512x512)
- Path: `team-photos/{teamId}_thumb.jpg` y `team-photos/{teamId}_full.jpg`
- Usar thumb en listas, full en detalles
- **No necesario por ahora**, el plan gratuito es más que suficiente

### Migración
- Los equipos existentes tendrán `photoUrl: null`
- Se mostrará icono por defecto (Icons.group)
- Admins pueden agregar foto cuando quieran
- No requiere migración de datos

### Compatibilidad
- ✅ Web: Funciona perfecto
- ✅ Android: Funciona perfecto
- ✅ iOS: Funciona perfecto (requiere permisos en Info.plist)
- ⚠️ Windows/Linux: image_picker tiene soporte limitado (solo para desarrollo)
