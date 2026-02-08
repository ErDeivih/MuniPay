# Mejora de Iconos - Calidad Alta

## Problema Actual
- Logo original: 2.11 MB (muy grande)
- flutter_launcher_icons redimensiona y pierde calidad
- Iconos se ven distorsionados o con baja calidad

## Solución

### Opción 1: Logo Optimizado (RECOMENDADA)
Crear una versión optimizada del logo específicamente para iconos:

**assets/logo_icon.png** - Tamaño ideal: 1024x1024 píxeles
- Máxima calidad para el icono original
- Sin compresión excesiva
- Usar esta versión para generar todos los iconos

Pasos:
1. Abrir `assets/logo.png` en un editor (Photoshop, GIMP, etc.)
2. Redimensionar a 1024x1024 manteniendo aspecto ratio
3. Exportar como PNG con calidad máxima
4. Guardar como `assets/logo_icon.png`

### Opción 2: Usar SVG (si tienes el original vectorial)
Si tienes el logo en formato vectorial (SVG, AI, EPS):
1. Exportar como PNG de 1024x1024
2. Usar ese archivo para los iconos

### Opción 3: Generar manualmente cada tamaño
Crear manualmente cada tamaño requerido:
- Android: 48, 72, 96, 144, 192 dp
- iOS: 20@2x, 20@3x, 29@2x, 29@3x, 40@2x, 40@3x, 60@2x, 60@3x, 76@1x, 76@2x, 83.5@2x, 1024@1x
- Web: 192x192, 512x512
- Windows: 256x256

## Cambio en pubspec.yaml

```yaml
flutter_launcher_icons:
  android: true
  ios: true
  web:
    generate: true
    background_color: "#ffffff"
    theme_color: "#0175C2"
  windows:
    generate: true
  image_path: "assets/logo_icon.png"  # ← CAMBIAR AQUÍ
  adaptive_icon_background: "#ffffff"
  adaptive_icon_foreground: "assets/logo_icon.png"  # ← CAMBIAR AQUÍ
  min_sdk_android: 21  # Mejor calidad en Android
```

## Alternativa: Usar el logo original sin redimensionar

Si quieres usar el logo tal cual en la app (no como icono), simplemente usa:
```dart
Image.asset('assets/logo.png', height: 120, fit: BoxFit.contain)
```

Esto ya lo tienes implementado correctamente en splash_screen y auth_screen.

## Próximos pasos
1. Optimiza el logo a 1024x1024 y guárdalo como `logo_icon.png`
2. Actualiza `pubspec.yaml`
3. Ejecuta: `dart run flutter_launcher_icons`
4. Compila de nuevo
