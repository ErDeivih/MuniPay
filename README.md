# MuniPay (autoalojado, sin Firebase)

MuniPay es una aplicación para gestionar multas, pagos y gastos de un equipo deportivo. Esta versión **ya no usa Firebase**: la app Flutter habla con una API propia que guarda todo en una base local (SQLite por defecto, PostgreSQL opcional) y las fotos en disco.

Cada instalación tiene su propia base y su propio servidor. No hay servidor central de MuniPay ni claves de terceros en el repositorio.

## Arrancar en 5 minutos (Docker)

Requisitos: Docker y Docker Compose. La primera vez tarda unos minutos porque compila la web de Flutter dentro de la imagen.

```bash
docker compose up --build
```

Abre <http://localhost:8080>. La primera vez se crea la semilla sintética y puedes entrar con:

| Usuario | Correo | Contraseña |
|---|---|---|
| Administrador demo | `demo@munipay.local` | `DemoLocal2026!` |
| Jugador demo | `jugador@munipay.local` | `JugadorLocal2026!` |
| Jugadora demo | `maria@munipay.local` | `MariaLocal2026!` |

El equipo demo se llama **Atlético Demo** y su código de invitación es `DEMO2026`.

Los datos quedan en el volumen Docker `munipay-data` (base y fotos). Para parar: `Ctrl+C` o `docker compose down`. Para borrar también los datos: `docker compose down -v`.

> La semilla demo se activa con `AUTO_SEED=true` (por defecto en `docker-compose.yml`). Si vas a usar la instalación con datos reales, pon `AUTO_SEED=false` en un `.env` y borra el volumen de prueba, o cambia la contraseña de la demo.

## Arrancar sin Docker (desarrollo)

Requisitos: Flutter 3.35+ (solo para compilar la web) y Node.js 22.5+ (probado con Node 24).

```bash
npm install
npm run seed      # crea la semilla demo (es idempotente)
npm run dev       # API + web compilada en http://localhost:8080
```

Si `build/web` no existe, compílalo antes:

```bash
flutter pub get
flutter build web --release
```

`npm run dev` sirve en el mismo puerto la API y la web compilada. En desarrollo también puedes arrancar solo la API y usar `flutter run -d chrome --dart-define=API_URL=http://localhost:8080`.

Para un Android real, compila la app con la URL de tu servidor:

```bash
flutter build apk --release --dart-define=API_URL=http://192.168.1.50:8080
```

(La compilación Android no se ha verificado en esta ronda; ver límites.)

## Variables de entorno

Copia `.env.example` a `.env` si quieres cambiar algo. No se sube ningún `.env`.

| Variable | Para qué | Por defecto |
|---|---|---|
| `PORT` | Puerto HTTP | `8080` |
| `DATABASE_PATH` | Ruta del fichero SQLite | `./data/munipay.db` (Docker: `/data/munipay.db`) |
| `DATABASE_URL` | Si existe y empieza por `postgres://`, usa PostgreSQL en vez de SQLite | vacío |
| `DATA_DIR` | Carpeta de la base y fotos | `./data` (Docker: `/data`) |
| `PUBLIC_URL` | URL pública para los enlaces de las fotos | el host de la petición |
| `CORS_ORIGIN` | Origen permitido | `*` |
| `SESSION_DAYS` | Días que dura una sesión | `30` |
| `BCRYPT_ROUNDS` | Coste de bcrypt para las contraseñas | `10` |
| `AUTO_SEED` | Crear la semilla demo si la base está vacía | `true` en desarrollo/Docker, `false` con `NODE_ENV=production` |
| `WEB_DIR` | Carpeta de la web compilada | `./build/web` |

### PostgreSQL opcional

El adaptador de PostgreSQL está incluido, pero en esta entrega solo se ha probado la ruta SQLite (ver `docs/AUTOALOJADO.md`). Para probarlo:

```bash
# En .env:
# DATABASE_URL=postgres://munipay:una-password-larga@postgres:5432/munipay
# POSTGRES_PASSWORD=una-password-larga
docker compose --profile postgres up --build
```

## Qué hace

- Registro e inicio de sesión con correo y contraseña (bcrypt + sesiones con token aleatorio; el token se guarda cifrado con SHA-256 en la base).
- Equipos, código de invitación de 8 caracteres, roles `admin` y `jugador`.
- Catálogo de sanciones (importe fijo o con multiplicador), multas, pagos parciales/totales, gastos del equipo y resumen financiero.
- Jugadores temporales y traspaso de multas/pagos al expulsar o cuando alguien abandona el equipo.
- Foto del equipo: se comprime en el navegador/móvil y se sube a la API; se guarda en disco (`data/uploads/team-photos`).
- Exportación de backup completo a Excel.
- Semilla sintética sin datos reales y usuario demo documentado.

## Capturas reales

Hechas con Playwright contra la app y el servidor de verdad, a 1280×800 y 390×844. Se regeneran con:

```bash
npm run dev       # en otra terminal, con la semilla demo
npm run capturas
```

Resultado en `docs/capturas/`:

- `login-1280.png`, `login-390.png`
- `equipos-1280.png`, `equipos-390.png`
- `inicio-1280.png`, `inicio-390.png`
- `multas-1280.png`, `multas-390.png`
- `pagos-1280.png`, `pagos-390.png`
- `ajustes-1280.png`, `ajustes-390.png`

## Pruebas

```bash
npm run test:api     # API y flujo principal (Node test, SQLite temporal)
flutter test         # modelos, validadores y widgets
flutter analyze
```

Las pruebas de la API cubren registro/login/sesión, permisos por rol, equipo e invitación, sanciones, multas, pagos con reversión, gastos, estadísticas, jugadores temporales, expulsión/abandono con traspaso, subida/borrado de foto y la semilla demo.

## Límites y lo que NO está verificado

- **No hay migración de datos desde Firebase.** Si tenías datos en un proyecto Firebase, esta versión no los importa.
- **No hay verificación por correo ni inicio con Google.** La autenticación es local con correo y contraseña. Tampoco se envían correos de recuperación: el administrador del servidor puede cambiar una contraseña con `npm run reset-password -- correo NuevaContraseña`.
- **Tiempo casi real por sondeo.** La app consulta la API cada pocos segundos para actualizar listas; no hay WebSockets. En un equipo pequeño va sobrado.
- **Fotos con URL no adivinable, no privadas.** Se sirven desde `/uploads/...` sin comprobar sesión para que funcionen con el visor de imágenes; la ruta lleva un sufijo aleatorio. Si necesitas privacidad estricta, pon el servidor detrás de un proxy con autenticación o cambia el visor.
- **SQLite está pensado para una sola instancia** del contenedor. Para varias instancias o más carga usa PostgreSQL.
- **Sin HTTPS incluido.** Si lo expones a Internet, ponlo detrás de un proxy inverso (Caddy, Nginx, Traefik) con TLS y copias de seguridad de `DATA_DIR`.
- **iOS/macOS, APK release y PostgreSQL** no se han probado en dispositivo/servidor en esta ronda; queda anotado en `docs/AUTOALOJADO.md`.
- El límite de tamaño de foto es 2 MB después de comprimir; formatos JPG, PNG y WEBP.

## Estructura

- `lib/`: app Flutter. La interfaz de datos está en `lib/data/muni_repository.dart` y la implementación HTTP en `lib/data/api_repository.dart`.
- `server/`: API Node/Express, SQLite/PostgreSQL, auth, semilla y pruebas.
- `docs/AUTOALOJADO.md`: informe técnico de lo hecho, inventario de lo que usaba Firebase y lo no verificado.
- `docs/notas-antiguas/`: las 9 notas antiguas de Firebase Storage, conservadas solo como histórico.
- `scripts/capturas.mjs`: capturas reproducibles con Playwright.

## Licencia

El repositorio no declara una licencia propia; decide su titular antes de redistribuirlo.
