# ⚽ MuniPay

> Aplicación Flutter para gestionar multas, sanciones y pagos de equipos deportivos.

[![Web App](https://img.shields.io/badge/Web-Live-blue)](https://multas-c2fed.web.app)
[![Android](https://img.shields.io/badge/Android-Download%20APK-green)](https://github.com/ErDeivih/MuniPay/releases/latest)
[![Flutter](https://img.shields.io/badge/Flutter-3.35.7-02569B?logo=flutter)](https://flutter.dev)
[![Firebase](https://img.shields.io/badge/Firebase-Hosting-orange?logo=firebase)](https://firebase.google.com)

## 🌐 Usar la Aplicación

### 🌍 Versión Web (Recomendado)
**→ [Abrir MuniPay Web](https://multas-c2fed.web.app)**

Accede directamente desde cualquier navegador. No requiere instalación.

### 📱 Versión Android
**→ [Descargar APK](https://github.com/ErDeivih/MuniPay/releases/latest/download/munipay-v1.0.0.apk)**

1. Descarga el APK (53MB)
2. Permite instalación desde fuentes desconocidas en tu dispositivo
3. Instala y ¡listo!

## 🚀 Características

- 👥 **Gestión de Equipos**: Crea equipos y añade miembros con código de invitación
- 💰 **Control de Multas**: Registra multas y penalizaciones por jugador
- 💳 **Pagos**: Seguimiento completo de pagos y deudas
- 💸 **Gastos del Equipo**: Administra gastos compartidos
- 📊 **Dashboard**: Estadísticas en tiempo real del equipo y jugadores
- 📤 **Exportar**: Genera reportes en Excel
- 🔐 **Roles**: Administradores y jugadores con permisos diferenciados

## 🛠️ Tecnologías

- **Flutter** 3.35.7
- **Firebase** (Authentication, Firestore)
- **Provider** (State Management)
- **Excel** (Exportación de datos)

## 📋 Requisitos Previos

- Flutter SDK >= 3.0.0
- Cuenta de Firebase (plan gratuito)
- Chrome (para desarrollo web)

## ⚙️ Instalación

1. Clona el repositorio:
```bash
git clone [URL_DEL_REPO]
cd multas2/flutter_multas
```

2. Instala las dependencias:
```bash
flutter pub get
```

3. Configura Firebase:
   - Crea un proyecto en [Firebase Console](https://console.firebase.google.com)
   - Habilita Authentication y Firestore
   - Descarga `google-services.json` (Android) y `GoogleService-Info.plist` (iOS)
   - Actualiza `lib/firebase_options.dart` con tus credenciales

4. Despliega las reglas de Firestore:
```bash
firebase deploy --only firestore:rules
firebase deploy --only firestore:indexes
```

## 🏃 Ejecutar la App

**Web (Chrome):**
```bash
flutter run -d chrome
```

**Android:**
```bash
flutter run -d android
```

**Windows:**
```bash
flutter run -d windows
```

## 📱 Uso

1. **Registro**: Crea una cuenta con email y contraseña
2. **Crear Equipo**: Como primer usuario, crea un equipo nuevo
3. **Invitar Miembros**: Comparte el código de invitación
4. **Gestionar**: Administradores pueden crear multas, registrar pagos y gestionar gastos

## 📂 Estructura del Proyecto

```
flutter_multas/
├── lib/
│   ├── config/         # Configuración (temas, constantes)
│   ├── models/         # Modelos de datos
│   ├── providers/      # State management (Provider)
│   ├── screens/        # Pantallas de la app
│   ├── services/       # Servicios (Firebase, exportación)
│   ├── utils/          # Utilidades y helpers
│   └── widgets/        # Widgets reutilizables
├── android/            # Configuración Android
├── ios/                # Configuración iOS
├── web/                # Configuración Web
└── windows/            # Configuración Windows
```

## 🔒 Seguridad

- Autenticación con Firebase Authentication
- Reglas de seguridad de Firestore implementadas
- Validación de permisos por rol (admin/jugador)

## 📄 Licencia

[Especifica tu licencia aquí]

## 👨‍💻 Autor

[Tu nombre/usuario]

---

**Nota**: Este proyecto está en desarrollo activo. Contribuciones son bienvenidas.
