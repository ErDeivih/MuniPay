# Script para Actualizar Fotos de Perfil en TeamMembers

## Problema
Los TeamMembers existentes no tienen el campo `userPhotoURL` porque fue añadido después de su creación.

## Solución Manual

### Opción 1: Automática con Cloud Function (Recomendado)
Ejecuta este código en Firebase Console > Firestore > ejecutar script:

```javascript
// Script para actualizar todos los TeamMembers con photoURL
async function updateTeamMembersWithPhotos() {
  const db = firebase.firestore();
  
  // Obtener todos los TeamMembers
  const teamMembersSnapshot = await db.collection('teamMembers').get();
  
  let updated = 0;
  let skipped = 0;
  
  for (const memberDoc of teamMembersSnapshot.docs) {
    const memberData = memberDoc.data();
    const userId = memberData.userId;
    
    // Si ya tiene foto, saltar
    if (memberData.userPhotoURL) {
      skipped++;
      continue;
    }
    
    // Obtener el perfil del usuario
    const userDoc = await db.collection('users').doc(userId).get();
    
    if (userDoc.exists) {
      const userData = userDoc.data();
      const photoURL = userData.photoURL;
      
      if (photoURL) {
        // Actualizar TeamMember con la foto
        await memberDoc.ref.update({
          userPhotoURL: photoURL
        });
        updated++;
        console.log(`✅ Actualizado ${memberData.userName}: ${photoURL}`);
      } else {
        console.log(`⏭️ ${memberData.userName} no tiene foto en su perfil`);
        skipped++;
      }
    } else {
      console.log(`❌ Usuario ${userId} no encontrado`);
      skipped++;
    }
  }
  
  console.log(`
📊 Resultado:
   ✅ Actualizados: ${updated}
   ⏭️ Omitidos: ${skipped}
   📝 Total: ${teamMembersSnapshot.docs.length}
  `);
}

// Ejecutar
updateTeamMembersWithPhotos();
```

### Opción 2: Mediante la App
**Se actualiza automáticamente:** Cuando los usuarios se vuelvan a logear y abran la app:
- Si tienen foto de Google, se guardará en su perfil (`users` collection)
- La próxima vez que alguien se una a un equipo, el campo `userPhotoURL` se añadirá automáticamente

**Para actualizar manualmente:**
1. Cada usuario debe hacer logout y volver a login
2. El sistema detectará si hay foto de Google y la guardará
3. Cuando se una a un nuevo equipo, el campo se añadirá

### Opción 3: Actualización Automática Progresiva
Los TeamMembers se actualizarán progresivamente:
- Nuevos miembros: Ya tendrán el campo al unirse
- Miembros existentes: La próxima vez que se actualice el TeamMember (cambio de rol, etc.)

## Verificar Actualización

### Firebase Console
1. Ir a Firestore > teamMembers
2. Seleccionar un documento
3. Verificar que tiene el campo `userPhotoURL`

### Desde la App
1. Abrir la app
2. Ir a "Miembros del Equipo"
3. Las fotos de perfil de Google deberían aparecer
4. Si no aparecen, el usuario debe hacer logout/login

## Notas Importantes
- ✅ Nuevos usuarios de Google: Foto se guarda automáticamente
- ✅ Usuarios de email/password: No tienen foto (ícono por defecto)
- ✅ Compatible con versiones anteriores (campo opcional)
- ✅ No afecta la funcionalidad existente

## Estado Actual
- UserProfile: ✅ Tiene campo `photoURL`
- TeamMember: ✅ Tiene campo `userPhotoURL`
- AuthService: ✅ Guarda foto al crear perfil con Google
- FirestoreService: ✅ Copia foto al crear TeamMember
- UI: ✅ Muestra fotos en Members y Settings

## Próximos Pasos
1. Esperar a que los usuarios hagan login con Google
2. Las fotos se guardarán automáticamente
3. Opcionalmente ejecutar el script para actualización masiva
