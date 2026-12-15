# MuniPay autoalojado sin Firebase — informe de entrega

Fecha: 15/12/2026
Copia de trabajo: `F:\Proyectos\munipay-autoalojado`
Rama: `autoalojado` (creada desde `6964f3d`, el `main` actual del repositorio en el clon local). Sin push y sin cambios en GitHub.
Commits de código: `663e962` (backend local) y `09fa02b` (app Flutter sin Firebase). El resto de esta entrega (Docker, README, capturas, notas y este informe) va en el commit siguiente.

## 1. Inventario de lo que usaba Firebase

Antes de tocar nada, `main` (`6964f3d`) era una app Flutter con estas dependencias y piezas de Firebase:

- **Paquetes (`pubspec.yaml`):** `firebase_core`, `firebase_auth`, `cloud_firestore`, `firebase_storage`, `google_sign_in`. En `pubspec.lock` había 20 paquetes de FlutterFire/Google Sign-In.
- **Configuración y reglas en la raíz:** `firebase.json`, `firestore.rules`, `firestore.indexes.json`, `storage.rules`. No había función en la nube (`functions/` no existía): todo eran reglas de Firestore/Storage y llamadas directas desde el cliente.
- **Arranque y conexión:** `lib/main.dart` inicializaba Firebase con la configuración que el usuario pegaba; `lib/firebase_options.dart` era una plantilla vacía; `lib/services/firebase_config_service.dart` y `lib/screens/firebase_setup_screen.dart` gestionaban esa configuración en tiempo de ejecución.
- **Autenticación:** `lib/services/auth_service.dart` usaba Firebase Auth (correo/contraseña, Google, verificación por email, recuperación por correo, vinculación de proveedores); `lib/screens/email_verification_screen.dart` usaba `FirebaseAuth.instance` directamente; `lib/screens/auth_screen.dart` tenía botón de Google y recuperación.
- **Datos:** `lib/services/firestore_service.dart` y `lib/services/backup_service.dart` hablaban con Firestore; varias pantallas (`settings_screen.dart`, `fines_screen.dart`) usaban `FirebaseFirestore.instance` directamente para consultas y streams; `lib/models/models.dart` importaba `cloud_firestore` (`DocumentSnapshot`, `Timestamp`, `FieldValue`).
- **Ficheros:** `lib/services/team_photo_service.dart` subía fotos a Firebase Storage y actualizaba Firestore; la foto estaba desactivada en Ajustes por el plan de Firebase.
- **Despliegue y pruebas:** `scripts/deploy-firebase.ps1` y `.sh`; `test-rules/` (tests de reglas con el emulador); `.github/workflows/release.yml` mencionaba Firebase; 9 notas de Storage en la raíz.

## 2. Qué se ha hecho

### 2.1 Backend propio y capa de repositorio

- `server/src/app.js`: API REST en Node/Express. Todas las operaciones que antes hacía Flutter contra Firestore/Storage pasan por aquí.
- `server/src/db.js`: adaptador de base con dos implementaciones:
  - **SQLite** por defecto usando `node:sqlite` (incluido en Node 22.5+; probado con Node 24). Fichero en `DATABASE_PATH` (por defecto `data/munipay.db`, en Docker `/data/munipay.db`).
  - **PostgreSQL** si `DATABASE_URL` empieza por `postgres://` o `postgresql://`, con `pg` y el mismo esquema (tablas con claves `TEXT`, `INTEGER`, `REAL` e índices).
  - Mismo esquema en ambos: `users`, `sessions`, `teams`, `team_members`, `invites`, `sanctions`, `temp_players`, `fines`, `payments`, `expenses`.
- `server/src/seed.js`: semilla sintética e idempotente (equipo «Atlético Demo», 3 usuarios, 5 sanciones, 9 multas, 7 pagos, 2 gastos y 1 jugador temporal). No hay datos reales.
- En Flutter, la capa de datos tiene una interfaz y una implementación:
  - `lib/data/muni_repository.dart`: interfaz `MuniRepository` con todas las operaciones de dominio.
  - `lib/data/api_repository.dart`: implementación `ApiMuniRepository` que llama a la API HTTP; los streams de Firestore se sustituyen por sondeo cada 4 s.
  - `lib/services/api_client.dart`: cliente HTTP con token Bearer y guardado de la sesión en `shared_preferences`.
  - `lib/services/repositorio.dart`: instancia única que usan las pantallas.
- Se eliminaron `firebase_core`, `firebase_auth`, `cloud_firestore`, `firebase_storage`, `google_sign_in`, `lib/firebase_options.dart`, `firebase_config_service.dart`, `firebase_setup_screen.dart`, `firestore_service.dart`, `email_verification_screen.dart`, reglas/configuración de Firebase, scripts de despliegue y `test-rules/`.

### 2.2 Autenticación local

- Registro y login con correo y contraseña.
- Contraseñas con **bcrypt** (`bcryptjs`; coste configurable con `BCRYPT_ROUNDS`, 10 por defecto).
- Sesiones con token aleatorio de 32 bytes (64 hex); en la base se guarda solo su SHA-256, con caducidad (`SESSION_DAYS`, 30 días). `logout` borra la sesión.
- La app guarda el token en `shared_preferences`; al arrancar se restaura con `GET /api/auth/me`.
- No hay verificación por correo ni inicio con Google. La recuperación por correo tampoco existe en modo autoalojado: se documenta y hay un script de servidor `npm run reset-password -- correo NuevaContraseña` que cambia la contraseña y cierra las sesiones abiertas.

### 2.3 Almacenamiento de ficheros en disco

- `POST /api/teams/:id/photo` recibe la imagen ya comprimida por la app (JPG/PNG/WEBP, máximo 2 MB), comprueba la firma binaria y la guarda en `DATA_DIR/uploads/team-photos/<teamId>_<sufijo>.<ext>`.
- Se sirve con `GET /uploads/...`. Al sustituir o borrar la foto se elimina el fichero anterior del disco; al borrar el equipo también se limpia la foto.
- La sección «Foto del Equipo» vuelve a estar visible en Ajustes para administradores.

### 2.4 API y permisos

Resumen de rutas principales (todas exigen `Authorization: Bearer <token>` salvo health, registro y login):

- Auth: `POST /api/auth/register`, `POST /api/auth/login`, `POST /api/auth/logout`, `GET /api/auth/me`, `PATCH /api/auth/profile`, `POST /api/auth/forgot-password`.
- Equipos: `GET/POST /api/teams`, `GET /api/teams/:id`, `POST /api/teams/join`, `POST /api/teams/:id/new-invite`, `POST /api/teams/:id/accepting-members`, `GET /api/teams/:id/members`, `GET /api/teams/:id/members/:userId/role`, `PATCH /api/teams/:id/members/:userId`, `POST /api/teams/:id/leave`, `POST /api/teams/:id/kick`, `POST/DELETE /api/teams/:id/photo`.
- Sanciones: `GET/POST /api/teams/:id/sanctions`, `PATCH/DELETE /api/sanctions/:id`.
- Temporales: `GET/POST /api/teams/:id/temp-players`, `DELETE /api/temp-players/:id`, `POST /api/temp-players/:id/link`.
- Multas: `GET/POST /api/teams/:id/fines`, `GET/DELETE /api/fines/:id`, `GET /api/teams/:id/players/:userId/fines`, estadísticas en `GET /api/teams/:id/stats`, `/players/:userId/stats` y `/financial-stats`.
- Pagos: `GET /api/teams/:id/payments`, `GET /api/teams/:id/fines/:fineId/payments`, `POST /api/fines/:id/payments`, `DELETE /api/payments/:id`.
- Gastos: `GET/POST /api/teams/:id/expenses`, `PATCH/DELETE /api/expenses/:id`.
- Salud: `GET /api/health`.

Permisos comprobados en servidor: solo miembros activos leen datos del equipo; solo administradores crean/editan/bastan sanciones, multas, pagos, gastos, invitaciones, foto, expulsiones y roles; un equipo no puede quedarse sin administrador al degradar; crear equipo deja al creador como `admin`; unirse exige código de invitación válido y equipo abierto; salir/expulsar traspasa multas y pagos a un jugador temporal y borra el equipo si se queda sin miembros o el último admin abandona con jugadores dentro.

### 2.5 Semilla y usuario demo

- Usuario administrador: `demo@munipay.local` / `DemoLocal2026!`.
- Jugador: `jugador@munipay.local` / `JugadorLocal2026!`.
- Jugadora: `maria@munipay.local` / `MariaLocal2026!`.
- Equipo: **Atlético Demo**, código de invitación `DEMO2026`.
- Cifras de la semilla: 9 multas, deuda total 25,50 €, pagado 17,00 €, pendiente 8,50 €, recaudado 17,00 €, gastado 14,90 €, disponible 2,10 €.

### 2.6 Limpieza de notas antiguas

Los 9 ficheros de notas de la raíz se movieron a `docs/notas-antiguas/` sin modificar su contenido:
`ACCOUNT_LINKING_COMPLETO.md`, `ACTIVAR_STORAGE.md`, `ACTUALIZAR_FOTOS_PERFIL.md`, `DIAGNOSTICO_STORAGE.md`, `ESTADO_STORAGE_DESHABILITADO.md`, `FOTOS_EQUIPOS_ANALISIS.md`, `MEJORA_ICONOS.md`, `SOLUCION_BUCKET_Y_CUENTAS.md`, `STORAGE_STATUS.md`.
También se retiró la captura antigua `docs/capturas/conexion-firebase.png`, que ya no describe la app actual.

## 3. Verificación ejecutada (resultados reales)

| Comprobación | Comando | Resultado |
|---|---|---|
| Pruebas API/flujo | `npm run test:api` | **9 tests, 9 pass, 0 fail** (auth, roles, equipos/invitaciones, sanciones, multas, pagos con reversión, gastos/finanzas, temporales/expulsión/abandono, foto en disco, logout, semilla demo). |
| Análisis Flutter | `flutter analyze --no-pub` | **No issues found**. |
| Pruebas Flutter | `flutter test --no-pub` | **9/9 pass** (validadores, modelos desde JSON de la API, widgets comunes). |
| Build web | `flutter build web --release --no-pub` | **OK**, `√ Built build\web`. |
| Docker build | `docker compose build` | **OK**: imagen `munipay-autoalojado-munipay:latest`; compila Flutter 3.35.7 y la web dentro de la imagen. |
| Docker up | `docker compose up -d` + `GET /api/health`, `/`, login demo, `GET /api/teams` | **OK**: health `{"ok":true,"database":"sqlite"}`, `/` HTTP 200, login `demo@munipay.local`, equipo `Atlético Demo` con código `DEMO2026`. |
| Docker foto y reinicio | subida/descarga/borrado de un JPEG de prueba contra la API del contenedor y `docker compose restart` | **OK**: subida 201, descarga 200 con los mismos 14 bytes, borrado 200 (`photoUrl: null`), health tras reiniciar 200. |
| PostgreSQL | contenedor temporal `postgres:16-alpine` en `127.0.0.1:55432` y script de humo con `createDb({databaseUrl})` | **OK**: health `database: "postgres"`, semilla, login, equipo, stats `25.5/17/8.5`, crear sanción/multa, registrar pago (queda `pagada`), crear gasto y borrar multa. |
| Capturas | `npm run capturas` con el servidor arrancado y Playwright 1.66 + Chrome instalado | **OK**: 12 capturas reales en `docs/capturas/`. |
| Secretos | búsqueda de `AIza...`, cabeceras de clave privada, tokens `ghp_`, `sk-`, `xox...`, `firebase`, `multas-c2fed`, ficheros `.env*` antes de los commits | Sin claves ni secretos reales. Solo existe `.env.example` con valores vacíos/ejemplo; las contraseñas demo son sintéticas y están documentadas a propósito. `data/`, `node_modules/` y `.env` están ignorados. |

## 4. Capturas reales

Todas en `docs/capturas/`, hechas con `scripts/capturas.mjs` (Playwright) contra la web compilada servida por la API real:

- `login-1280.png`, `login-390.png`
- `equipos-1280.png`, `equipos-390.png`
- `inicio-1280.png`, `inicio-390.png`
- `multas-1280.png`, `multas-390.png`
- `pagos-1280.png`, `pagos-390.png`
- `ajustes-1280.png`, `ajustes-390.png`

Para regenerarlas: arrancar `npm run dev` (o `docker compose up`) con la semilla demo y ejecutar `npm run capturas`.

## 5. Qué NO está verificado / límites

- **Migración de datos desde Firebase:** no implementada ni probada. Esta versión empieza con una base nueva.
- **APK Android / iOS / macOS:** no se ha compilado ni probado un APK nuevo ni iOS/macOS en esta ronda. La app sigue teniendo el código Flutter y el `API_URL` por `dart-define`, pero no se ha ejecutado `flutter build apk` ni probado en dispositivo físico.
- **Google Sign-In y recuperación por correo:** eliminados a propósito; no hay sustituto OAuth ni SMTP.
- **Tiempo real auténtico:** los streams se resuelven con sondeo cada 4 s; no hay WebSocket/SSE. Puede haber hasta ~4 s de retraso entre dos dispositivos.
- **Privacidad de fotos:** las fotos se sirven desde `/uploads` sin sesión, con nombre aleatorio. No es un almacén privado; para privacidad estricta hace falta proxy/autenticación o cambiar el visor.
- **HTTPS y copias de seguridad:** no incluidos. Para exponerlo a Internet hace falta proxy inverso con TLS y copia de `DATA_DIR`.
- **SQLite en varias réplicas:** no soportado; usar PostgreSQL si se escala horizontalmente.
- **PostgreSQL en docker compose:** el adaptador se probó contra un contenedor PostgreSQL temporal y por separado; no se ejecutó el perfil `postgres` completo de `docker-compose.yml` en esta ronda (el archivo sí pasa `docker compose config` en el servicio por defecto).
- **Correo de invitación:** sigue siendo un código de 8 caracteres que se comparte a mano; no hay envío de emails.
- **Datos de la semilla:** son inventados; las fechas se generan relativas al día de creación de la semilla.
