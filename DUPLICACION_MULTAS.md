# Sistema de Duplicación de Multas

## 📋 Descripción

Sistema que permite a los administradores duplicar el monto de las multas cuando un jugador no paga en el tiempo establecido. El admin tiene control total sobre cuándo duplicar y puede deshacer la acción si se equivoca.

## ✨ Características

### 1. Duplicación Manual (Solo Admins)
- ✅ Botón "Duplicar" visible solo para administradores
- ✅ Solo disponible para multas con monto pendiente > 0
- ✅ Cada duplicación multiplica el monto actual por 2
- ✅ Se puede duplicar múltiples veces: x2, x4, x8, x16...

### 2. Confirmación con Preview
Al pulsar "Duplicar", se muestra un diálogo con:
- Monto actual
- Monto nuevo (el doble)
- Aviso de que quedará registrado en historial
- Botones: Cancelar / Duplicar

### 3. Deshacer Duplicación
- ✅ Botón "Deshacer" visible cuando hay duplicaciones
- ✅ Vuelve al monto anterior (no al original, sino al anterior)
- ✅ También con confirmación y preview
- ✅ Actualiza automáticamente el estado de la multa

### 4. Registro Completo
Cada duplicación/deshacer queda registrada con:
- Acción realizada (duplicar/deshacer)
- Monto anterior
- Monto nuevo
- Fecha y hora
- Quién lo realizó (nombre y ID)
- Número de veces duplicada en ese momento

### 5. Visualización en Detalle
- **Badge naranja** cuando la multa está duplicada
- Muestra: "Multa Duplicada Nx" (N = número de veces)
- Información del monto original vs monto actual
- **Historial completo** de todas las duplicaciones/deshacer
  - Icono ↑ rojo para duplicaciones
  - Icono ↓ verde para deshacer
  - Monto anterior → Monto nuevo
  - Quién lo realizó

## 🔧 Implementación Técnica

### Modelo Fine (models.dart)
```dart
class Fine {
  // ... campos existentes
  
  // Nuevos campos para duplicación
  final int vecesDuplicada;           // 0, 1, 2, 3...
  final double montoOriginal;          // Monto inicial
  final List<Map<String, dynamic>> historialDuplicaciones;
  
  // Constructor con valores por defecto
  Fine({
    // ...
    this.vecesDuplicada = 0,
    double? montoOriginal,
    List<Map<String, dynamic>>? historialDuplicaciones,
  })  : montoOriginal = montoOriginal ?? monto,
        historialDuplicaciones = historialDuplicaciones ?? [];
}
```

### FirestoreService
```dart
// Duplicar multa
Future<void> duplicateFine({
  required String fineId,
  required String userId,
  required String userName,
}) async {
  // 1. Leer multa actual
  // 2. Calcular nuevo monto (actual * 2)
  // 3. Crear entrada en historial
  // 4. Actualizar multa con:
  //    - Nuevo monto
  //    - Nuevo montoPendiente
  //    - vecesDuplicada++
  //    - historialDuplicaciones actualizado
}

// Deshacer última duplicación
Future<void> undoDuplicateFine({
  required String fineId,
  required String userId,
  required String userName,
}) async {
  // 1. Verificar que haya duplicaciones
  // 2. Obtener monto anterior del historial
  // 3. Recalcular estado según nuevo monto
  // 4. Crear entrada en historial (tipo "deshacer")
  // 5. Actualizar multa
}
```

### Pantalla FineDetailScreen
- Convertida a StatefulWidget para manejar estado `_isProcessing`
- Detecta si usuario es admin con `TeamProvider.isAdmin`
- Muestra botones solo si: `isAdmin && montoPendiente > 0`
- Métodos `_duplicateFine()` y `_undoDuplicate()` con diálogos de confirmación

## 📊 Flujo de Uso

### Escenario 1: Primera Duplicación
1. Admin entra en detalle de multa de 10€ pendiente
2. Pulsa botón **"Duplicar"**
3. Ve preview: 10€ → 20€
4. Confirma
5. Multa ahora es de 20€
6. Badge naranja: "Multa Duplicada 1x"
7. Historial muestra: "Duplicada: €10.00 → €20.00 | Por: Admin"

### Escenario 2: Segunda Duplicación
1. Jugador sigue sin pagar la multa de 20€
2. Admin pulsa **"Duplicar x2"**
3. Ve preview: 20€ → 40€
4. Confirma
5. Multa ahora es de 40€
6. Badge: "Multa Duplicada 2x"
7. Historial muestra ambas duplicaciones

### Escenario 3: Deshacer por Error
1. Admin se equivoca y duplica
2. Pulsa botón **"Deshacer"**
3. Ve preview: 40€ → 20€
4. Confirma
5. Vuelve a 20€
6. Badge: "Multa Duplicada 1x"
7. Historial muestra la acción de deshacer

### Escenario 4: Pago Parcial con Multa Duplicada
- Multa duplicada: 40€ (original 10€)
- Jugador paga 15€
- Pendiente: 25€
- **Botón "Duplicar" sigue disponible**
- Si duplica: 80€ - 15€ = 65€ pendiente
- Si deshace: 20€ - 15€ = 5€ pendiente

## 🎯 Casos de Uso

### ✅ Permitidos
- Duplicar multa pendiente
- Duplicar multa parcialmente pagada
- Duplicar varias veces seguidas
- Deshacer después de duplicar
- Duplicar después de deshacer

### ❌ NO Permitidos
- Duplicar multa totalmente pagada (botón oculto)
- Deshacer si no hay duplicaciones (botón oculto)
- Jugadores NO pueden duplicar/deshacer (botón oculto)

## 📝 Estructura Historial

Cada entrada en `historialDuplicaciones`:
```dart
{
  'accion': 'duplicar' | 'deshacer',
  'montoAnterior': 10.0,
  'montoNuevo': 20.0,
  'fecha': Timestamp,
  'realizadoPor': 'USER_ID',
  'realizadoPorNombre': 'Nombre Completo',
  'vecesDuplicada': 1,
}
```

## 🚀 Deployment

- **Commit:** 7da96f4
- **Rama:** production
- **Deploy:** ✅ Firebase Hosting
- **URL:** https://multas-c2fed.web.app

## 🔮 Mejoras Futuras (Opcionales)

1. **Notificación al Jugador**
   - Email automático: "Tu multa ha sido duplicada por impago"

2. **Duplicación Automática**
   - Programada: Si no paga en X días, duplicar automáticamente
   - Con aviso previo al jugador

3. **Límite de Duplicaciones**
   - Máximo 3 duplicaciones (x8)
   - Prevenir montos excesivos

4. **Duplicación Parcial**
   - Duplicar solo el 50% en lugar del 100%
   - Más flexible para diferentes políticas

5. **Reporte de Morosos**
   - Lista de jugadores con multas duplicadas
   - Ordenados por cantidad de duplicaciones

---

**Última actualización:** 9 de febrero de 2026  
**Estado:** ✅ Implementado y desplegado en producción  
**Versión:** 1.0.4
