# MuniPay

Multas, pagos y gastos de tu equipo deportivo, en un solo sitio. Los jugadores ven lo que deben; los administradores del equipo registran multas, pagos y gastos y exportan todo a Excel.

**→ Abrir la aplicación web: <https://multas-c2fed.web.app>**

---

## Para quien usa MuniPay

### Instalar

**En el móvil o el ordenador (recomendado, sin descargar nada)**

1. Abre <https://multas-c2fed.web.app> en el navegador.
2. Instálala como una app:
   - **Android (Chrome):** menú ⋮ → *Instalar aplicación* (o *Añadir a pantalla de inicio*).
   - **iPhone/iPad (Safari):** botón *Compartir* → *Añadir a pantalla de inicio*.
   - **Ordenador (Chrome o Edge):** icono de instalar en la barra de direcciones.
3. Se abrirá a pantalla completa, como cualquier otra app. Se actualiza sola al abrirla con conexión.

**APK para Android**

1. Descarga el `.apk` de la [última versión publicada](https://github.com/ErDeivih/MuniPay/releases/latest) (descarga el archivo `.apk` directamente, no hace falta descomprimir nada).
2. Ábrelo desde el móvil. Android te pedirá permiso para instalar desde ese navegador o gestor de archivos («fuentes desconocidas»); concédelo solo para esta instalación.
3. Requiere Android 7.0 o superior.
4. Si ya tenías instalada una versión anterior y Android dice que no se puede actualizar, desinstálala primero e instala la nueva (ocurre si la versión nueva está firmada por otra clave o tiene otro identificador de paquete; tus datos están en la nube, no en el móvil, así que no se pierden).

La versión para iPhone es la web instalada desde Safari (no hay app nativa de iOS).

### Qué puedes hacer

1. **Crea una cuenta** con correo y contraseña (mínimo 6 caracteres) o con Google. Tendrás que verificar el correo antes de entrar.
2. **Crea un equipo** (serás su administrador) **o únete a uno** con el código de invitación que te dé tu administrador (8 caracteres; los equipos antiguos tienen 6).
3. **Si eres jugador:** ves tus multas, lo que has pagado y lo que te queda, y las del resto del equipo.
4. **Si eres administrador:** además, creas el catálogo de sanciones, pones multas, registras pagos, apuntas gastos del equipo (balones, cenas…), ves el saldo disponible, promueves o expulsas miembros, cierras el equipo a nuevos miembros, cambias el código de invitación y exportas todo a Excel.
5. **Si te vas del equipo,** tus multas y pagos se conservan a nombre de un «jugador temporal» para no descuadrar las cuentas; si vuelves, el administrador puede vincularlo contigo.

### Privacidad

- **Qué se guarda:** tu nombre y apellidos, tu correo, un nombre de usuario (opcional), tu foto de perfil si entras con Google, y los datos de los equipos en los que estás (multas, pagos, gastos, miembros).
- **Quién lo ve:** solo tú ves tu perfil completo. **Los miembros de tu mismo equipo ven tu nombre, tu correo y tu foto, y las multas y pagos del equipo.** Gente que no está en tu equipo no puede ver nada de eso: se comprueba en el servidor con las reglas de seguridad de Firebase (ver `firestore.rules` y los tests de `test-rules/`).
- **Dónde se guarda:** en Google Firebase (Authentication y Cloud Firestore), proyecto `multas-c2fed`. No hay publicidad, ni analítica, ni se venden datos.
- **Fotos de equipo:** son opcionales; solo las pueden subir los administradores y solo las ven los miembros del equipo (siempre que Storage esté activado en el proyecto).
- **Borrar tus datos:** de momento la app no tiene un botón para borrar la cuenta. Si quieres que se borre tu cuenta y tus datos, [abre una incidencia en GitHub](https://github.com/ErDeivih/MuniPay/issues) o pídeselo al administrador de tu equipo.
- Los códigos de invitación dan acceso a un equipo: compártelos solo con los jugadores y cámbialos desde Ajustes si se difunden.

---

## Para quien desarrolla

### Requisitos

- Flutter 3.35.x (Dart 3.9) y Chrome para web.
- Para Android: JDK 17 (`JAVA_HOME` apuntando a él) y el SDK de Android (plataforma 36, build-tools 35, NDK 27 — Gradle descarga lo que falte si hay licencias aceptadas).
- Para los tests de reglas: Node 18+ y Java 11+ (el emulador de Firebase).

### Puesta en marcha

```bash
git clone https://github.com/ErDeivih/MuniPay
cd MuniPay
flutter pub get
flutter run -d chrome        # web
flutter run                  # Android con un dispositivo conectado
```

`lib/firebase_options.dart` ya apunta al proyecto `multas-c2fed` (esas claves son identificadores públicos de cliente, no secretos). Para usar tu propio proyecto de Firebase: `flutterfire configure`, y despliega ahí las reglas.

### Compilar

```bash
flutter build web --release                 # web → build/web
flutter build apk --debug                   # Android, para probar
flutter build apk --release                 # Android, ver "Firma" más abajo
```

**Firma del APK.** Si existe `android/key.properties` (local, ignorado por Git) el build `release` se firma con ese keystore. Si no existe, el build **no falla**: firma con la clave de depuración local y avisa. Ese APK vale para probar, **no** para publicar ni para actualizar una app instalada con otro firmante.
`android/app/google-services.json` y `ios/Runner/GoogleService-Info.plist` también están ignorados; no se suben.

### Tests

```bash
flutter analyze
flutter test                      # validadores, modelos y widgets (sin Firebase)

cd test-rules && npm install
npm test                          # 45 tests de reglas de Firestore y Storage con el emulador
```

`npm test` arranca el emulador de Firebase solo (`firebase emulators:exec`) y comprueba, entre otras cosas, que un equipo no lee los pagos de otro, que nadie se autopromociona a admin y que Storage solo admite al administrador del equipo.

### Seguridad y reglas

- `firestore.rules` y `storage.rules` son la fuente de verdad. Resumen: cada usuario solo lee su perfil; un equipo solo lo ven sus miembros; los equipos no se pueden listar; solo el creador (al crear el equipo) o un admin existente puede dar rol de admin; el alta por invitación exige un código válido de la colección `invites/{código}` (solo lectura por id).
- Equipos creados antes de este cambio: cuando su admin abre el equipo, la app registra su código actual en `invites/` automáticamente.
- Estructura: `lib/models`, `lib/providers` (Provider), `lib/screens`, `lib/services` (Firebase, exportación), `lib/utils`, `lib/widgets`.

---

## Para David: lo que solo puedes hacer tú

Este código está preparado, pero estas cuatro cosas dependen de tus credenciales y de decisiones tuyas. Hasta que las hagas, la demo en vivo sigue con las reglas antiguas.

### 1. Desplegar las reglas (lo más urgente)

Las reglas del repositorio ya no coinciden con las desplegadas. Mientras no las despliegues, cualquier cuenta registrada puede leer pagos y usuarios de otros equipos y hacerse admin.

```bash
firebase login
firebase use multas-c2fed
firebase deploy --only firestore:rules,firestore:indexes,storage
```

Antes, mira en [Firebase Console](https://console.firebase.google.com) → Firestore → Reglas cuáles son las que hay ahora (y Storage → Reglas). Si el bucket de Storage no está creado, `deploy --only storage` falla; sin él las fotos de equipo no funcionan (necesita plan Blaze) y el resto de la app no se ve afectado.

**Después de desplegar (importante):**

- Publica también la web nueva (`flutter build web --release && firebase deploy --only hosting`). La web antigua usaba consultas que las reglas nuevas rechazan (por ejemplo, buscar equipos por código), así que **reglas y web nueva deben salir juntas**.
- Los equipos que ya existen siguen funcionando: cuando su administrador abre el equipo, la app registra el código en `invites/`. Hasta entonces, nadie podrá unirse con ese código. Dile a los administradores que entren una vez.
- Mira en Authentication → Usuarios si hay cuentas que no reconoces y valora cambiar los códigos de invitación de equipos reales (Ajustes → Código de invitación → Generar nuevo): los códigos antiguos de 6 caracteres se pudieron enumerar mientras las reglas antiguas estaban activas.
- Comprueba una vez con dos cuentas de prueba de dos equipos distintos que cada una solo ve lo suyo.
- En Authentication → Settings, activa la protección contra enumeración de correos («Email enumeration protection») si está disponible. La app ya no pregunta si un correo existe antes de registrarse; con esa opción activa, Firebase tampoco distingue «correo ya registrado» de otros errores.

### 2. Firmar el APK con tu keystore

Con la clave de depuración el APK se instala pero no sirve para distribuir. Para publicar:

1. Localiza el keystore con el que firmaste `v1.0.2` (el de `android/key.properties` de tu otra máquina). Si lo perdiste, no se podrá actualizar sobre esa versión: habrá que pedir desinstalar y reinstalar.
2. Crea `android/key.properties` (no se sube a Git) con:
   ```
   storeFile=../ruta/a/tu-keystore.jks
   storePassword=...
   keyAlias=...
   keyPassword=...
   ```
3. `flutter build apk --release` → `build/app/outputs/flutter-apk/app-release.apk`.
4. Comprueba la firma y anota el SHA-256 para la release:
   ```bash
   apksigner verify --verbose --print-certs app-release.apk
   certutil -hashfile app-release.apk SHA256     # Windows
   ```

**Decisión pendiente — identificador del paquete.** El APK publicado (`v1.0.2`) se instaló como `com.example.flutter_multas`; el código actual usa `com.multas.app` desde hace varios commits. Android los trata como apps distintas: una convivirá con la otra y no se actualizarán entre sí. Elige uno: si mantienes `com.multas.app`, avisa de que es una instalación nueva; si prefieres actualizar la anterior, cambia `applicationId` en `android/app/build.gradle.kts` al antiguo. Registra en Firebase (Configuración del proyecto → tu app Android) el paquete y la huella SHA-1/SHA-256 de tu keystore, necesarios para «Continuar con Google».

### 3. Publicar la release

1. Sube `version` en `pubspec.yaml` (p. ej. `1.1.0+2`; el número tras `+` es el `versionCode` y tiene que subir siempre).
2. GitHub → Releases → *Draft a new release* → crea la etiqueta (`v1.1.0`), adjunta el `.apk` firmado, pega el SHA-256 en las notas y publica.
3. Prueba el APK en un móvil real antes de anunciarlo: registro con correo, verificación, crear equipo, invitar con código con otra cuenta, multa, pago, exportar Excel.

### 4. Otras decisiones que son tuyas

- **Licencia:** este repositorio no tiene ninguna; elige una y añade el archivo `LICENSE`.
- **Política de privacidad y borrado de cuenta:** la app aún no tiene pantalla de política ni botón de borrar cuenta (ver «Privacidad» arriba). Antes de difundirla fuera de un equipo piloto conviene añadirlas.
- **Dependencias:** hay 94 paquetes con versiones nuevas incompatibles con las restricciones actuales (FlutterFire, Google Sign-In…). No es urgente para el piloto; conviene actualizarlas en bloque con tiempo de pruebas.

---

## Licencia

Sin licencia por ahora (ver arriba).

## Autor

[ErDeivih](https://github.com/ErDeivih)
