# 🚀 Plan de Optimización Firestore - Rama `optimization`

## ⚠️ **IMPORTANTE: Rama Experimental**

Esta rama `optimization` es para **EXPERIMENTAR** sin romper producción.

**Workflow:**
1. ✅ Implementar optimizaciones en `optimization`
2. ✅ Medir mejoras (antes vs después)
3. ✅ Validar que funcionalidad se mantiene
4. ✅ Si mejora >50% → Merge a `production`
5. ❌ Si no funciona → Revertir, aprender, iterar

---

## 📊 **Baseline Actual (SIN OPTIMIZACIONES)**

### **Lecturas Firestore por Sesión Típica:**

| Acción | Lecturas | Costo |
|--------|----------|-------|
| Login + Cargar Team | 10 | $0.000036 |
| Ver Multas (500 docs) | 500 | $0.0018 |
| Ver Pagos (300 docs) | 300 | $0.00108 |
| Ver Gastos (100 docs) | 100 | $0.00036 |
| Ver Estadísticas (reload datos) | 900 | $0.00324 |
| Crear 1 Multa | 2 | $0.0000072 |
| **TOTAL por sesión** | **~1812** | **$0.0065** |

### **Proyección con 100 usuarios activos/día:**

- **Lecturas/día:** 181,200
- **Lecturas/mes:** 5,436,000
- **Costo/mes:** ~$19.50 USD (pasa del límite gratuito de 50k/día)

### **🔴 PROBLEMA:**
Con 100 usuarios activos diarios, la app consume 3.6x el límite gratuito.

---

## ✅ **Optimizaciones Implementadas**

### **1. Caché Local con Hive** ✅

**Archivo:** `lib/services/cache_service.dart`

**Qué cachea:**
- Teams
- Team Members
- Fines
- Payments
- Expenses

**TTL (Time To Live):** 30 minutos

**Ahorro estimado:**
- **Sin caché:** 1812 lecturas/sesión
- **Con caché:** 200 lecturas/sesión (solo updates)
- **Reducción:** 89%

**Flujo:**
1. Usuario abre app → CacheService.getCachedFines()
2. Si caché válido (< 30 min) → Mostrar datos del caché (0 lecturas Firestore)
3. Si caché expiró → Leer de Firestore + Cachear (500 lecturas, pero solo 1x cada 30 min)

---

### **2. Agregaciones Pre-Calculadas** ✅

**Archivos:**
- `lib/models/team_stats.dart`
- `lib/services/stats_aggregation_service.dart`

**Problema Original:**
- Pantalla de estadísticas lee TODAS las multas (500 docs) + TODOS los pagos (300 docs) + TODOS los gastos (100 docs)
- Total: 900 lecturas CADA VEZ que abres estadísticas

**Solución:**
- Nueva collection `teamStats` con 1 documento por equipo
- Contiene totales pre-calculados:
  - Total multas, total pagado, balance
  - Stats por jugador (top 10)
  - Stats por sanción (top 10)
  - Stats mensuales (últimos 12 meses)

**Ahorro:**
- **Sin agregaciones:** 900 lecturas
- **Con agregaciones:** 1 lectura
- **Reducción:** 99.9%

**Actualización:**
- Cuando se crea/edita/elimina multa/pago/gasto → `StatsAggregationService` actualiza el documento `teamStats`
- Actualización incremental (solo suma/resta valores, no recalcula todo)

---

### **3. Paginación en Listas** 📋 PENDIENTE

**Archivos a modificar:**
- `lib/screens/fines_screen.dart`
- `lib/screens/payments_screen.dart`
- `lib/screens/expenses_screen.dart`

**Problema:**
- Lista de multas carga TODAS las multas (500 docs) de una vez
- ScrollController no impide que Firestore las lea todas

**Solución:**
- Cargar 20 multas iniciales
- Botón "Cargar más" → Siguientes 20
- Query paginada con `.limit(20)` + `.startAfter(lastDoc)`

**Ahorro:**
- **Sin paginación:** 500 lecturas (cargar todas las multas)
- **Con paginación:** 20 lecturas (solo 1 página)
- **Reducción:** 96%

**Implementación:**
```dart
// ANTES (malo)
final fines = await _firestore
  .collection('fines')
  .where('teamId', isEqualTo: teamId)
  .get();

// DESPUÉS (optimizado)
final fines = await _firestore
  .collection('fines')
  .where('teamId', isEqualTo: teamId)
  .orderBy('fecha', descending: true)
  .limit(20)
  .get();

// Cargar más
final moreFines = await _firestore
  .collection('fines')
  .where('teamId', isEqualTo: teamId)
  .orderBy('fecha', descending: true)
  .startAfterDocument(lastDocument)
  .limit(20)
  .get();
```

---

### **4. Optimizar Listeners (snapshots → get)** 📋 PENDIENTE

**Problema:**
- `snapshots()` mantiene conexión en tiempo real constante
- Firestore cobra por CADA cambio recibido
- Pantallas que no necesitan actualización en vivo están desperdiciando recursos

**Solución:**
- Usar `get()` en lugar de `snapshots()` donde no sea crítico
- Mantener `snapshots()` SOLO en:
  - Home screen (balance en tiempo real)
  - Chat (si existiera)

**Ejemplo:**
```dart
// ANTES (listener permanente)
Stream<List<Fine>> getFines(String teamId) {
  return _firestore
    .collection('fines')
    .where('teamId', isEqualTo: teamId)
    .snapshots()
    .map((snapshot) => ...);
}

// DESPUÉS (lectura bajo demanda)
Future<List<Fine>> getFines(String teamId) async {
  final snapshot = await _firestore
    .collection('fines')
    .where('teamId', isEqualTo: teamId)
    .get();
  
  return snapshot.docs.map((doc) => Fine.fromJson(doc.data())).toList();
}
```

---

### **5. Índices Compuestos** 📋 PENDIENTE

**Problema:**
- Queries complejas sin índice son lentas
- Firestore puede hacer lectura completa de collection

**Solución:**
- Crear índices en Firebase Console para queries frecuentes

**Índices necesarios:**
```
Collection: fines
Fields: teamId ASC, fecha DESC
```

```
Collection: payments
Fields: teamId ASC, fechaPago DESC
```

```
Collection: expenses
Fields: teamId ASC, fecha DESC
```

**Cómo crear:**
1. Firebase Console → Firestore → Indexes
2. Copiar URLs de error en consola (Flutter las muestra)
3. Click en URL → Auto-crear índice

---

### **6. Firestore Persistence (Offline Mode)** 📋 PENDIENTE

**Problema:**
- Sin conexión → App no funciona
- Con conexión mala → Lecturas lentas

**Solución:**
- Habilitar persistencia local de Firestore
- Firestore cachea automáticamente datos
- Sin conexión → App sigue funcionando (modo offline)

**Implementación:**
```dart
// En main.dart
await FirebaseFirestore.instance.settings = Settings(
  persistenceEnabled: true,
  cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
);
```

**Beneficio:**
- Datos offline gratis (no cuenta como lectura)
- Mejor UX (app funciona sin internet)

---

### **7. Lazy Loading de Imágenes** 📋 PENDIENTE

**Problema:**
- Cargar foto de perfil de 30 jugadores → 30 lecturas de Storage
- Storage cobra por GB descargado

**Solución:**
- Comprimir imágenes a 200x200px (ya implementado)
- Cachear con `cached_network_image` (ya instalado)
- Lazy load (solo cargar imágenes visibles en pantalla)

---

## 📊 **Proyección Post-Optimización**

### **Lecturas por Sesión (CON TODAS LAS OPTIMIZACIONES):**

| Acción | Antes | Después | Reducción |
|--------|-------|---------|-----------|
| Login + Team | 10 | 10 | 0% |
| Ver Multas (500) | 500 | 20 (paginado) + 0 (caché) | 96-100% |
| Ver Pagos (300) | 300 | 20 (paginado) + 0 (caché) | 93-100% |
| Ver Gastos (100) | 100 | 20 (paginado) + 0 (caché) | 80-100% |
| Ver Estadísticas | 900 | 1 (agregaciones) | 99.9% |
| Crear Multa | 2 | 2 + 1 (actualizar stats) | -50% |
| **TOTAL** | **1812** | **~100** | **94.5%** |

### **Proyección 100 usuarios/día:**

- **Lecturas/día:** 10,000 (vs 181,200 antes)
- **Lecturas/mes:** 300,000 (vs 5,436,000 antes)
- **Costo/mes:** **GRATIS** (< 50k/día)

### **🎯 RESULTADO:**
Con optimizaciones, la app puede escalar a **500+ usuarios activos/día** sin salir del plan gratuito.

---

## 🧪 **Plan de Testing**

### **Fase 1: Medir Baseline** (Esta semana)
1. ✅ Instalar Analytics
2. ✅ Compilar app en rama `optimization`
3. ⏳ Usar app normalmente 3 días
4. ⏳ Anotar:
   - Lecturas Firestore/día (Firebase Console)
   - Tiempo de carga de pantallas
   - Experiencia de usuario

### **Fase 2: Implementar Optimizaciones** (Próxima semana)
1. ✅ Caché con Hive
2. ✅ Agregaciones pre-calculadas
3. ⏳ Paginación en listas
4. ⏳ Optimizar listeners
5. ⏳ Índices compuestos
6. ⏳ Firestore persistence

### **Fase 3: Medir Mejoras** (Semana 3)
1. Compilar app optimizada
2. Usar app normalmente 3 días
3. Comparar:
   - Lecturas/día (esperado: -90%)
   - Tiempo de carga (esperado: -50%)
   - Tamaño caché local (< 10MB)

### **Fase 4: Validar Funcionalidad** (Semana 3)
- ✅ Crear multa → ¿Stats se actualizan?
- ✅ Registrar pago → ¿Balance correcto?
- ✅ Ver estadísticas offline → ¿Funciona?
- ✅ 30 min después → ¿Caché se refresca?

### **Fase 5: Merge a Production** (Semana 4)
Si todo funciona:
```bash
git checkout production
git merge optimization
git push
```

---

## 🚨 **Posibles Problemas y Soluciones**

### **Problema 1: Caché desactualizado**
**Síntoma:** Usuario A crea multa, Usuario B no la ve (porque tiene caché viejo)

**Solución:**
- Reducir TTL de 30 min a 5 min
- Invalidar caché cuando usuario hace una acción (crear/editar/eliminar)
- Botón "Refrescar" para forzar recarga

### **Problema 2: Stats inconsistentes**
**Síntoma:** Total de multas en stats no coincide con la lista

**Solución:**
- Botón "Recalcular Stats" en settings (admin only)
- Llama a `StatsAggregationService.rebuildTeamStats()`

### **Problema 3: Paginación confusa**
**Síntoma:** Usuario no sabe que hay más multas (botón "Cargar más" escondido)

**Solución:**
- Mostrar "Mostrando 20 de 500 multas"
- Auto-cargar al hacer scroll (infinite scroll)

### **Problema 4: Hive crashea en web**
**Síntoma:** Error al abrir app en navegador

**Solución:**
- Hive soporta web con `hive_flutter`
- Si falla, usar `shared_preferences` para web

---

## 📝 **Checklist de Implementación**

### **Hoy (9 de febrero):**
- [x] Instalar Hive + dependencies
- [x] Crear CacheService
- [x] Crear TeamStats model
- [x] Crear StatsAggregationService
- [x] Actualizar main.dart para inicializar caché
- [ ] Integrar CacheService en FirestoreService
- [ ] Actualizar FirestoreService para usar agregaciones
- [ ] Compilar y testear

### **Mañana (10 de febrero):**
- [ ] Implementar paginación en fines_screen
- [ ] Implementar paginación en payments_screen
- [ ] Implementar paginación en expenses_screen
- [ ] Añadir botón "Cargar más"
- [ ] Compilar y testear

### **Semana próxima:**
- [ ] Cambiar snapshots() a get() en pantallas no críticas
- [ ] Crear índices compuestos en Firebase Console
- [ ] Habilitar Firestore persistence
- [ ] Integrar AnalyticsService para tracking
- [ ] Medir diferencia antes/después

---

## 🎯 **KPIs de Éxito**

| Métrica | Antes | Meta | Actual |
|---------|-------|------|--------|
| Lecturas/sesión | 1812 | < 200 | ⏳ TBD |
| Tiempo carga Multas | 3s | < 0.5s | ⏳ TBD |
| Tiempo carga Stats | 5s | < 0.3s | ⏳ TBD |
| Costo/mes (100 users) | $19.50 | $0 (gratis) | ⏳ TBD |
| Funciona offline | ❌ | ✅ | ⏳ TBD |

---

## 📚 **Recursos y Referencias**

### **Documentación Oficial:**
- [Firestore Best Practices](https://firebase.google.com/docs/firestore/best-practices)
- [Hive Documentation](https://docs.hivedb.dev/)
- [Firebase Pricing](https://firebase.google.com/pricing)

### **Ejemplos de Optimización:**
- [Flutter Firestore Pagination](https://firebase.google.com/docs/firestore/query-data/query-cursors)
- [Hive for Flutter](https://github.com/hivedb/hive)

---

**Última actualización:** 9 de febrero de 2026  
**Autor:** Sistema de Optimización MuniPay  
**Rama:** optimization
