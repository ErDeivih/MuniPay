# 🌳 **Guía de Ramas Git para Principiantes**

## 📍 **Estado Actual**

Estás en la rama `optimization` (experimental, NO tocar para mejoras de producción)

```
Ramas actuales:
├── main (producción original)
├── production (mejoras para deployar) ← USA ESTA PARA MEJORAS
└── optimization (experimentos) ← NO TOCAR
```

---

## 🔄 **Cómo Funciona el Sistema de Ramas**

### **Analogía Simple:**

Imagina que tienes **3 copias de tu proyecto** en el mismo directorio:

1. **`main`** = Versión estable original
2. **`production`** = Versión con mejoras listas para usar ← **USA ESTA**
3. **`optimization`** = Versión experimental con optimizaciones ← **NO TOCAR**

**PERO** solo ves UNA copia a la vez. Git "intercambia" los archivos automáticamente cuando cambias de rama.

---

## 🚀 **CÓMO HACER MEJORAS EN PRODUCCIÓN (SIN TOCAR OPTIMIZATION)**

### **Paso 1: Guardar trabajo actual en optimization**

```powershell
cd e:\pruebasprogramacion\multas2\flutter_multas

# Verificar en qué rama estás
git branch --show-current
# Output: optimization

# Guardar todos los cambios
git add .
git commit -m "WIP: trabajo en optimization (no tocar)"
git push
```

### **Paso 2: Cambiar a rama production**

```powershell
# Cambiar a production
git checkout production

# Git automáticamente:
# - Guarda archivos de optimization
# - Pone archivos de production en el directorio
# - DESAPARECEN los archivos de optimization (cache_service.dart, etc.)
```

### **Paso 3: Hacer mejoras en production**

```powershell
# Ya estás en production
# Modifica archivos (bug fix, nueva feature pequeña, etc.)

# Ejemplo: Arreglar un bug en home_screen.dart
# 1. Editas el archivo en VS Code
# 2. Guardas cambios

# Compilar para testear
flutter build web --release

# Si funciona bien, hacer commit
git add .
git commit -m "fix: descripción del bug arreglado"
git push

# Deploy a producción
firebase deploy --only hosting
```

### **Paso 4: Volver a optimization (cuando quieras)**

```powershell
# Cambiar a optimization
git checkout optimization

# Los archivos de optimization vuelven a aparecer
# Sigues con experimentos de optimización
```

---

## 🔀 **Comandos Rápidos para Cambiar de Rama**

### **Ver en qué rama estás:**
```powershell
git branch --show-current
# Output: optimization o production o main
```

### **Ver todas las ramas:**
```powershell
git branch -a
# Output:
#   main
# * optimization  ← La estrella indica donde estás
#   production
```

### **Cambiar de rama:**

```powershell
# A production (para hacer mejoras y deployar)
git checkout production

# A optimization (para experimentos)
git checkout optimization

# A main (versión original, casi nunca usarás)
git checkout main
```

---

## ⚠️ **Regla de Oro**

### **Para MEJORAS en la app desplegada:**
```powershell
git checkout production  # ← Cambiar SIEMPRE a production
# Hacer cambios
git add .
git commit -m "mejora X"
git push
flutter build web --release
firebase deploy --only hosting
```

### **Para OPTIMIZACIONES experimentales:**
```powershell
git checkout optimization  # ← Usar optimization
# Experimentar con caché, agregaciones, etc.
git add .
git commit -m "experimento X"
git push
# NO DEPLOYAR
```

---

## 📂 **¿Qué Pasa con los Archivos al Cambiar?**

### **Ejemplo Práctico:**

**En rama `optimization`** (donde estás ahora):
```
lib/services/
├── cache_service.dart ← EXISTE (lo creaste)
├── optimized_firestore_service.dart ← EXISTE
└── stats_aggregation_service.dart ← EXISTE
```

**Si cambias a `production`:**
```powershell
git checkout production
```

**En rama `production`:**
```
lib/services/
# cache_service.dart ← NO EXISTE
# optimized_firestore_service.dart ← NO EXISTE
# stats_aggregation_service.dart ← NO EXISTE
```

**Git automáticamente:**
- Eliminó esos 3 archivos del directorio
- Porque en `production` nunca los creaste

**Si vuelves a `optimization`:**
```powershell
git checkout optimization
```

**Los archivos vuelven a aparecer** como si nada hubiera pasado.

---

## 🎯 **Flujo de Trabajo Recomendado**

### **Día a día:**

1. **Mejora urgente en producción:**
   ```powershell
   git checkout production
   # Hacer cambios
   git add . && git commit -m "fix: bug X"
   git push
   firebase deploy --only hosting
   ```

2. **Experimentar con optimizaciones:**
   ```powershell
   git checkout optimization
   # Experimentar
   git add . && git commit -m "test: optimización Y"
   git push
   # NO deployar
   ```

3. **Las optimizaciones funcionan bien:**
   ```powershell
   # Estás en optimization, todo OK
   git checkout production
   git merge optimization  # Traer optimizaciones a production
   flutter build web --release
   firebase deploy --only hosting
   ```

---

## ⚠️ **Errores Comunes**

### **Error 1: Intentar cambiar de rama con cambios sin guardar**

```powershell
# Modificaste archivos en optimization
git checkout production

# Git dice: ERROR! Tienes cambios sin guardar
```

**Solución:**
```powershell
# Guardar cambios
git add .
git commit -m "WIP: guardando trabajo"

# Ahora sí cambiar
git checkout production
```

---

### **Error 2: No saber en qué rama estás**

```powershell
# Antes de hacer CUALQUIER cosa
git branch --show-current

# Si estás en optimization y quieres hacer mejoras:
git checkout production
```

---

### **Error 3: Deployar optimization por error**

```powershell
# NUNCA hagas esto en optimization:
git checkout optimization
flutter build web --release
firebase deploy --only hosting  # ❌ MAL!

# Primero cambiar a production:
git checkout production
flutter build web --release
firebase deploy --only hosting  # ✅ BIEN!
```

---

## 🧠 **Explicación Simple de las Optimizaciones**

Imagina que tienes una tienda de ropa:

### **❌ ANTES (Sin Optimización):**

**Cliente:** "Quiero ver todas las camisetas rojas"

**Tú:**
1. Vas al almacén
2. Traes TODAS las camisetas (1000 camisetas) ← Lento, cansado
3. Separas las rojas (50 camisetas)
4. Se las muestras al cliente

**Problema:** Cada vez que un cliente pregunta, vas al almacén y traes TODO.

**Costo:** Mucho esfuerzo (= lecturas Firestore caras)

---

### **✅ DESPUÉS (Con Optimización):**

#### **Optimización 1: Caché (CacheService)**

**Cliente:** "Quiero ver camisetas rojas"

**Tú:**
1. Miras en TU MOSTRADOR (caché local) ← Rápido
2. Si las tienes (< 30 min) → Las muestras ← 0 viajes al almacén
3. Si no las tienes → Vas al almacén, las traes, las guardas en el mostrador

**Resultado:** 
- Primer cliente: 1 viaje al almacén
- Siguientes clientes (30 min): 0 viajes
- **Ahorro: 90%**

```dart
// ANTES: Ir al almacén (Firestore) siempre
final multas = await firestore.collection('fines').get(); // 500 lecturas

// DESPUÉS: Mirar mostrador primero
final cached = CacheService().get('fines_$teamId'); // 0 lecturas
if (cached != null) return cached; // Encontrado!

// Si no hay caché, entonces ir al almacén
final multas = await firestore.collection('fines').get(); // 500 lecturas
CacheService().cache('fines_$teamId', multas); // Guardar en mostrador
```

---

#### **Optimización 2: Agregaciones (TeamStats)**

**Cliente:** "¿Cuánto dinero hay en total?"

**❌ ANTES:**
1. Traes TODAS las facturas (900 facturas)
2. Las sumas una por una
3. Le dices el total

**Costo:** 900 lecturas

**✅ DESPUÉS:**
- Tienes un **papel pegado en la pared** con el total actualizado
- Cliente pregunta → Miras el papel → Le dices el total

**Costo:** 1 lectura

**¿Cómo se actualiza el papel?**
Cada vez que vendes algo (crear multa), actualizas el papel:
```
Total antes: €1000
Nueva multa: €10
Total ahora: €1010 ← Actualizar papel
```

```dart
// ANTES: Leer 900 documentos para sumar
final fines = await firestore.collection('fines').get(); // 500 lecturas
final payments = await firestore.collection('payments').get(); // 300 lecturas
final expenses = await firestore.collection('expenses').get(); // 100 lecturas
final total = calcularTotal(fines, payments, expenses); // Mucho trabajo

// DESPUÉS: Leer 1 documento con el total
final stats = await firestore.collection('teamStats').doc(teamId).get(); // 1 lectura
final total = stats.totalBalance; // Ya calculado!
```

---

#### **Optimización 3: Paginación (Pendiente implementar)**

**Cliente:** "Quiero ver camisetas"

**❌ ANTES:**
- Traes TODAS las camisetas (500) de una vez
- Cliente solo ve 20 en la pantalla
- **Desperdicio:** Traer 480 que no se ven

**✅ DESPUÉS:**
- Traes solo 20 camisetas
- Cliente quiere más → Botón "Ver más" → Traes otras 20
- **Ahorro:** 500 lecturas → 20 lecturas (96%)

---

## 📊 **Resumen de Ahorros**

| Acción | ANTES | DESPUÉS | Explicación |
|--------|-------|---------|-------------|
| Ver multas 1ª vez | 500 lecturas | 500 lecturas | Ir al almacén |
| Ver multas 2ª vez (mismo día) | 500 lecturas | **0 lecturas** | Usar mostrador (caché) |
| Ver estadísticas | 900 lecturas | **1 lectura** | Leer papel en pared (stats) |
| Ver multas (con paginación) | 500 lecturas | **20 lecturas** | Traer solo lo visible |

**Total sesión típica:**
- ANTES: 1812 lecturas
- DESPUÉS: ~100 lecturas
- **Ahorro: 94.5%**

---

## 🎮 **Comandos Útiles - Cheat Sheet**

```powershell
# ¿Dónde estoy?
git branch --show-current

# Ver todas las ramas
git branch -a

# Cambiar de rama
git checkout nombre_rama

# Guardar cambios antes de cambiar
git add .
git commit -m "mensaje"

# Ver diferencias entre ramas
git diff main optimization

# Ver archivos que cambiaron
git diff --name-only main optimization

# Traer cambios de otra rama
git checkout production
git merge optimization
```

---

## 🚨 **RESUMEN RÁPIDO**

### **Para hacer MEJORAS en la app:**
```powershell
cd e:\pruebasprogramacion\multas2\flutter_multas

# 1. Guardar trabajo en optimization
git add .
git commit -m "WIP: trabajo en optimization"

# 2. Cambiar a production
git checkout production

# 3. Hacer cambios, compilar, deployar
# (modificar archivos)
git add .
git commit -m "fix: mejora X"
git push
flutter build web --release
firebase deploy --only hosting

# 4. Volver a optimization
git checkout optimization
```

---

**Última actualización:** 9 de febrero de 2026  
**Autor:** Guía de ramas Git
