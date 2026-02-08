# 🔍 Diagnóstico de Problemas con Storage e Imágenes

## ❌ Error Principal: ERR_BLOCKED_BY_CLIENT

**Causa:** Extensiones del navegador bloqueando peticiones a Firebase

### ✅ Soluciones:

1. **Desactiva bloqueadores de anuncios:**
   - AdBlock
   - uBlock Origin
   - Privacy Badger
   - Cualquier extensión anti-rastreo

2. **Prueba en modo incógnito:**
   - Presiona `Ctrl + Shift + N` (Chrome)
   - Las extensiones están desactivadas por defecto

3. **Lista blanca:**
   - Añade `*.firebaseapp.com` y `*.googleapis.com` a la lista blanca de tu bloqueador

---

## 📦 Verificar si las imágenes se suben realmente

### Paso 1: Ve a Firebase Console
👉 https://console.firebase.google.com/project/multas-c2fed/storage

### Paso 2: Busca la carpeta `team-photos`

**Si existe la carpeta:**
- ✅ Las imágenes SÍ se están subiendo
- El problema es solo de visualización (cache/CORS)

**Si NO existe la carpeta:**
- ❌ Las imágenes NO se están subiendo
- Revisa los logs de la consola (F12)

### Paso 3: Verifica el bucket
Tu bucket debería ser: `multas-c2fed.firebasestorage.app`

---

## 📧 Cuentas Google vs Email/Password

### ⚠️ IMPORTANTE:

Firebase **NO asocia automáticamente** cuentas con el mismo email si usas diferentes proveedores:

| Método | ID Usuario | ¿Se asocia? |
|--------|-----------|-------------|
| Google Sign-In | `google.com:user@mail.com` | ❌ NO |
| Email/Password | `password:user@mail.com` | ❌ NO |

**Resultado:** Son **2 cuentas DIFERENTES** aunque tengan el mismo email.

### ✅ Recomendación:
- Usa **solo UN método** de login por email
- Si ya tienes cuenta Google, sigue usando Google
- Si quieres cambiar, necesitarías código para vincular cuentas

---

## 🔧 Pasos de Diagnóstico

### 1. Abre la consola del navegador (F12)
   - Pestaña **Console** para ver errores
   - Pestaña **Network** para ver peticiones

### 2. Intenta subir una imagen

### 3. Busca en Network:
   - Petición a `firebasestorage.googleapis.com`
   - Estado: **200 OK** = éxito
   - Estado: **403** = problema de permisos
   - Estado: **404** = bucket no existe

### 4. Si ves ERR_BLOCKED_BY_CLIENT:
   - **NO es un problema de tu código**
   - Es el bloqueador de anuncios
   - Desactívalo temporalmente

---

## 🌐 Prueba Rápida

1. **Abre en modo incógnito:** `Ctrl + Shift + N`
2. **Ve a:** https://multas-c2fed.web.app
3. **Inicia sesión** con tu cuenta
4. **Sube una imagen** del equipo
5. **¿Aparece ahora?**
   - ✅ SÍ → Era el bloqueador
   - ❌ NO → Hay otro problema (envía captura de F12)

---

## 📝 Próximos Pasos

Si después de:
- Desactivar bloqueadores
- Probar en incógnito
- Verificar Storage Console

**Aún no funciona**, envía:
1. Captura de la pestaña **Console** (F12)
2. Captura de la pestaña **Network** (F12)
3. Captura de Firebase Storage Console
