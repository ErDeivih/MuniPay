# MuniPay

Multas, pagos y gastos de tu equipo deportivo, en un solo sitio. Los jugadores ven lo que deben; los administradores del equipo registran multas, pagos y gastos y exportan todo a Excel.

**MuniPay no tiene servidor central.** Cada equipo usa su propia copia, conectada a su propio proyecto de Firebase gratuito (plan Spark de Google). Esta app no trae ningún proyecto «de fábrica»: la descargas, la conectas a tu Firebase en el primer arranque y tus datos quedan solo en tu proyecto, no en el de ningún tercero.

## Capturas

| Entrar | Conectar con tu Firebase |
|---|---|
| <img src="docs/capturas/01-acceso.png" alt="Pantalla de acceso a MuniPay" width="360" /> | <img src="docs/capturas/conexion-firebase.png" alt="Pantalla «Conecta tu Firebase»" width="270" /> |

---

## Tu propio MuniPay en unos 15 minutos

Necesitas: una cuenta de Google, un ordenador (Windows, macOS o Linux) para dos pasos de configuración, y el móvil. No necesitas saber programar.

### Paso 1. Crea tu proyecto de Firebase (gratis)

1. Entra en [console.firebase.google.com](https://console.firebase.google.com) y pulsa **«Crear un proyecto»**.
2. Ponle un nombre, por ejemplo `multas-de-mi-equipo`. Google te propondrá un **ID de proyecto** (algo como `multas-de-mi-equipo-12345`): apúntalo, lo necesitarás en el Paso 3.
3. Cuando pregunte por Google Analytics, puedes decir que no.
4. Ya dentro de tu proyecto:
   - **Firestore:** menú «Compilación → Firestore Database» → «Crear base de datos» → modo **producción** → elige una región europea si te la ofrece.
   - **Inicio de sesión:** «Compilación → Authentication» → «Empezar» → pestaña «Método de inicio de sesión» → activa **«Correo electrónico/contraseña»**.
   - **Fotos de equipo (opcional):** «Compilación → Cloud Storage» → «Empezar». Si tu plan no lo muestra, la app funciona igual sin fotos.

### Paso 2. Registra tu app y copia su configuración

1. En la pantalla general del proyecto, pulsa el icono **Web** (`</>`).
2. Registra una app con el nombre `MuniPay` (no marques nada más).
3. Firebase te mostrará un bloque `firebaseConfig = { ... }` con claves como `apiKey`, `authDomain`, `projectId` y `appId`. **Esas son las que pegarás en la app** (Paso 5).

> Si además vas a usar el APK en Android y quieres «Continuar con Google», registra también una app **Android** con el nombre de paquete **`com.multas.app`** y descarga su `google-services.json`: la app lo importa directamente. Para entrar con correo basta la configuración web del paso anterior.

### Paso 3. Despliega las reglas de seguridad con el script (1 comando)

Las reglas son lo que impide que un equipo vea los datos de otro. Están en este repositorio ya escritas; el script las sube a tu proyecto.

1. Instala [Node.js](https://nodejs.org) (versión LTS; siguiente, siguiente, instalar).
2. Descarga este repositorio: en GitHub, botón verde **Code → Download ZIP**, y descomprímelo.
3. Abre una terminal en la carpeta descomprimida:
   - **Windows:** PowerShell.
   - **macOS/Linux:** Terminal.
4. Instala la herramienta de Firebase e inicia sesión una sola vez:

   ```bash
   npm install -g firebase-tools
   firebase login
   ```

5. Ejecuta el script de despliegue con el ID de tu proyecto:

   ```powershell
   # Windows
   powershell -ExecutionPolicy Bypass -File .\scripts\deploy-firebase.ps1 -ProjectId TU-ID-DE-PROYECTO
   ```

   ```bash
   # macOS / Linux
   ./scripts/deploy-firebase.sh --project TU-ID-DE-PROYECTO
   ```

   El script despliega reglas e índices y te imprime los enlaces de la consola para los dos ajustes manuales que Firebase no permite por comando (el siguiente paso).

### Paso 4. Dos ajustes manuales en la consola (2 minutos)

1. **Protección contra enumeración de correos:** en [Authentication → Configuración](https://console.firebase.google.com/project/) de tu proyecto, activa **«Protección contra la enumeración de correos electrónicos» (Email enumeration protection)**.
2. Confirma que el método **Correo electrónico/contraseña** quedó activado (Paso 1).

### Paso 5. Descarga la app y pégale tu configuración

- **Android:** descarga el `.apk` de la [última versión publicada](https://github.com/davidperezvelasco/MuniPay/releases/latest) y ábrelo (Android pedirá permiso para instalar desde el navegador; concédeselo solo para esa instalación). Requiere Android 7 o superior.
- **Web:** la misma release incluye `munipay-web.zip` (carpeta lista para servir desde cualquier hosting estático) y en la sección de desarrollo se explica cómo servirla en tu propio Firebase Hosting.

Al abrirla por primera vez verás **«Conecta tu Firebase»**: pega el JSON del Paso 2 (o importa el `google-services.json`), pulsa **«Comprobar y guardar»** y listo: la conexión queda guardada en ese dispositivo.

![Pantalla de conexión con Firebase](docs/capturas/conexion-firebase.png)

### Paso 6. Hazte administrador y crea tu equipo

1. Crea tu cuenta con correo y contraseña y verifica el correo que te llega.
2. En «Mis Equipos», pulsa **Crear Equipo**. Al crear el equipo **quedas como administrador automáticamente**: no hay ningún ajuste especial para el dueño del proyecto, y nadie puede autoascenderse a administrador desde la app.
3. Comparte el **código de invitación** (8 caracteres) con tus compañeros para que se unan como jugadores. Puedes promover administradores desde Ajustes → Miembros del Equipo.
4. Si algún día te quedas sin administradores en un equipo: entra en la consola de **tu** proyecto, ve a Firestore → `teamMembers` → el documento `<id-del-equipo>_<tu-id-de-usuario>` y cambia el campo `rol` a `admin`. Solo el dueño del proyecto puede hacerlo así; desde la app está cerrado a propósito.

Para cambiar de proyecto o desconectar un dispositivo: **Ajustes → Conexión con Firebase** (cambiar conexión / borrar conexión; tus datos siguen en tu Firebase, no se borran).

---

## Qué puedes hacer con MuniPay

1. **Crea una cuenta** con correo y contraseña o con Google (si lo activaste). Tendrás que verificar el correo antes de entrar.
2. **Crea un equipo** (serás su administrador) **o únete a uno** con el código de invitación que te dé tu administrador.
3. **Si eres jugador:** ves tus multas, lo que has pagado y lo que te queda, y las del resto del equipo.
4. **Si eres administrador:** además, creas el catálogo de sanciones, pones multas, registras pagos, apuntas gastos del equipo (balones, cenas…), ves el saldo disponible, promueves o expulsas miembros, cierras el equipo a nuevos miembros, cambias el código de invitación y exportas todo a Excel.
5. **Si te vas del equipo,** tus multas y pagos se conservan a nombre de un «jugador temporal» para no descuadrar las cuentas; si vuelves, el administrador puede vincularlo contigo.

## Privacidad

- **Tu proyecto, tus datos:** todo se guarda en el Firebase que conectaste (plan Spark de Google). No hay publicidad, ni analítica nuestra, ni servidor intermedio de MuniPay.
- **Quién ve qué:** solo tú ves tu perfil completo. Los miembros de tu mismo equipo ven tu nombre, tu correo y tu foto, y las multas y pagos del equipo. Gente de otros equipos no puede ver nada de eso: lo comprueba el servidor con las reglas de seguridad desplegadas en el Paso 3 (pruebas en `test-rules/`).
- **Borrar tus datos:** la app aún no tiene botón de borrar cuenta. Como dueño del proyecto puedes borrar usuarios en Authentication y documentos en Firestore desde la consola de tu proyecto.
- Los códigos de invitación dan acceso a un equipo: compártelos solo con los jugadores y cámbialos desde Ajustes si se difunden.

## Problemas típicos

- **«Firebase no ha aceptado la conexión»:** pegaste la configuración de otro proyecto, o mezclaste el `appId` de una app con la `apiKey` de otra. Copia el bloque entero de una sola app registrada.
- **Entrar da error de permisos:** casi siempre es porque faltan las reglas del Paso 3 o no activaste «Correo electrónico/contraseña» en Authentication.
- **El script falla al desplegar Storage:** tu proyecto aún no tiene bucket; créalo en la consola (Storage → Empezar) y repite el script. Sin fotos, la app funciona igual.
- **«Continuar con Google» no aparece o falla en Android:** actívalo en Authentication → Método de inicio de sesión, registra la app Android con el paquete `com.multas.app` y añade la huella SHA-1 del certificado de firma (ver «Firma» abajo).
- **Cuotas del plan gratuito:** para un equipo normal no se notan; si exportas copias muy a menudo podrían aparecer límites diarios de lectura.

---

## Para quien desarrolla

### Requisitos

- Flutter 3.35.x (Dart 3.9) y Chrome para web.
- Para Android: JDK 17 (`JAVA_HOME` apuntando a él) y el SDK de Android (plataforma 36, build-tools 35, NDK 27; Gradle descarga lo que falte si hay licencias aceptadas).
- Para los tests de reglas: Node 18+ y Java 11+ (el emulador de Firebase).

### Puesta en marcha

```bash
git clone https://github.com/davidperezvelasco/MuniPay
cd MuniPay
flutter pub get
flutter run -d chrome        # web
flutter run                  # Android con un dispositivo conectado
```

No hay proyecto Firebase incrustado: al arrancar sin conexión guardada verás la pantalla «Conecta tu Firebase». Para desarrollo rápido puedes pegar la configuración de tu proyecto de pruebas (esos valores son identificadores públicos de cliente, no secretos) o importarla desde un archivo. La conexión se guarda con `shared_preferences` y se aplica con `Firebase.initializeApp` antes de crear los proveedores.

`lib/firebase_options.dart` queda como plantilla opcional por si alguien prefiere compilar con su proyecto incrustado vía `flutterfire configure`; la app ya no lo importa y no debe contener el proyecto de nadie. Cambiar de proyecto en caliente (Ajustes) cierra sesión, borra la app Firebase actual y la recrea con la nueva configuración.

### Compilar

```bash
flutter build web --release                 # web → build/web
flutter build apk --debug                   # Android, para probar
flutter build apk --release                 # Android, ver «Firma»
```

**Nombre de paquete.** El único paquete de Android de esta app es **`com.multas.app`** (`namespace` y `applicationId` en `android/app/build.gradle.kts`, e `iosBundleId` en iOS). La APK antigua v1.0.2 publicada usaba `com.example.flutter_multas` (el de la plantilla de Flutter), así que la nueva se instala como app distinta: quien tenga la anterior debe desinstalarla. Como los datos viven en el Firebase de cada usuario, la instalación nueva arranca con el proyecto que conecte.

**Firma del APK.** Si existe `android/key.properties` (local, ignorado por Git) el build `release` se firma con ese keystore. Si no existe, el build **no falla**: firma con la clave de depuración local y avisa. Ese APK vale para probar, **no** para publicar ni para actualizar una app instalada con otro firmante. Para registrar la huella SHA-1 (Google Sign-In en Android):

```bash
keytool -list -v -keystore android/munipay.keystore -alias TU_ALIAS
```

`android/app/google-services.json` y `ios/Runner/GoogleService-Info.plist` están ignorados; no se suben.

### Publicar una versión (GitHub Actions)

El workflow [`.github/workflows/release.yml`](.github/workflows/release.yml) se dispara al crear una etiqueta `v*`: analiza, prueba, compila el APK release y la web, calcula SHA-256 y adjunta todo a una GitHub Release. También puede lanzarse a mano («Run workflow») para compilar sin publicar.

Secretos del repositorio para firmar con tu clave (opcional; sin ellos el APK sale firmado con depuración y el workflow avisa):

| Secreto | Valor |
|---|---|
| `ANDROID_KEYSTORE_BASE64` | `base64 -w0 tu-clave.jks` |
| `ANDROID_KEY_ALIAS` | alias de la clave |
| `ANDROID_KEY_PASSWORD` | contraseña de la clave |
| `ANDROID_STORE_PASSWORD` | contraseña del keystore |

Nunca subas el keystore al repositorio. Sube `versionCode`/`versionName` en `pubspec.yaml` antes de crear la etiqueta.

### Tests

```bash
flutter analyze
flutter test                                # validadores, modelos, parser de conexión, widgets
cd test-rules && npm test                   # reglas de Firestore/Storage con el emulador
```

Las reglas (`firestore.rules`, `storage.rules`) y los índices (`firestore.indexes.json`) son los que despliegan los scripts de `scripts/`. El test del emulador cubre, entre otros casos, que el creador de un equipo queda como administrador al crearlo y que nadie puede hacerse administrador fuera de esa ventana.

### Servir la web en tu propio Firebase Hosting (opcional)

```bash
flutter build web --release
firebase deploy --only hosting --project TU-ID-DE-PROYECTO
```

El `firebase.json` del repo ya sirve `build/web` con reescritura a `index.html` y cabeceras de caché correctas para la PWA.

## Licencia

Este repositorio **no tiene fichero `LICENSE`**: no puede darse por licenciado. Si quieres usarlo o reutilizarlo, pregúntale antes al autor.

## Presentación

[Ficha de presentación en el portfolio](https://davidperezvelasco.github.io/proyectos/munipay/)
