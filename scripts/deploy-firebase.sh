#!/usr/bin/env bash
# Despliega en TU proyecto de Firebase las reglas de seguridad y los índices
# de MuniPay, y te deja la lista de lo que hay que activar a mano en la consola.
#
# Uso:
#   ./scripts/deploy-firebase.sh --project mi-equipo-12345
#   ./scripts/deploy-firebase.sh mi-equipo-12345        # también vale
#   FIREBASE_PROJECT_ID=mi-equipo-12345 ./scripts/deploy-firebase.sh
#   ./scripts/deploy-firebase.sh --project mi-equipo-12345 --dry-run   # no despliega
#
# Necesitas: Node.js y la Firebase CLI con sesión iniciada (`firebase login`).
set -euo pipefail

PROJECT_ID="${FIREBASE_PROJECT_ID:-}"
DRY_RUN=0

while [[ $# -gt 0 ]]; do
  case "$1" in
    --project) PROJECT_ID="${2:?Falta el valor de --project}"; shift 2 ;;
    --project=*) PROJECT_ID="${1#*=}"; shift ;;
    --dry-run) DRY_RUN=1; shift ;;
    -h|--help)
      sed -n '2,11p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    -*) echo "Opción no reconocida: $1" >&2; exit 2 ;;
    *) PROJECT_ID="$1"; shift ;;
  esac
done

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

step()  { printf '\n==> %s\n' "$*"; }
ok()    { printf '    OK: %s\n' "$*"; }
warn()  { printf '    OJO: %s\n' "$*" >&2; }

step 'MuniPay - despliegue de reglas e índices en tu Firebase'

if [[ -z "$PROJECT_ID" ]]; then
  read -r -p 'Escribe el ID de tu proyecto Firebase (ej. mi-equipo-12345): ' PROJECT_ID
fi
if ! [[ "$PROJECT_ID" =~ ^[a-z][a-z0-9-]{4,28}[a-z0-9]$ ]]; then
  echo "«$PROJECT_ID» no parece un ID de proyecto Firebase válido." >&2
  exit 1
fi
ok "Proyecto destino: $PROJECT_ID"

step 'Comprobando la Firebase CLI'
if ! command -v firebase >/dev/null 2>&1; then
  echo 'No encuentro el comando firebase. Instálalo con:' >&2
  echo '  npm install -g firebase-tools' >&2
  echo 'y luego inicia sesión con:  firebase login' >&2
  exit 1
fi
if [[ "$DRY_RUN" -eq 1 ]]; then
  # En modo prueba ni siquiera invocamos el CLI (puede tardar en responder).
  ok 'firebase encontrado (versión no consultada en modo --dry-run).'
else
  ok "firebase encontrado ($(firebase --version))"
fi

if [[ "$DRY_RUN" -eq 0 ]]; then
  if ! firebase login:list >/dev/null 2>&1; then
    warn 'No parece que haya sesión iniciada. Abriendo el login en el navegador…'
    firebase login
  else
    ok 'Sesión de Firebase activa.'
  fi
else
  warn 'Modo --dry-run: no compruebo la sesión ni despliego nada.'
fi

step "Desplegando: firebase deploy --only firestore:rules,firestore:indexes,storage --project $PROJECT_ID"
if [[ "$DRY_RUN" -eq 1 ]]; then
  printf '    (dry-run) Ejecutaría en %s : firebase deploy --only firestore:rules,firestore:indexes,storage --project %s\n' "$REPO_ROOT" "$PROJECT_ID"
else
  cd "$REPO_ROOT"
  if ! firebase deploy --only firestore:rules,firestore:indexes,storage --project "$PROJECT_ID"; then
    warn "El despliegue ha devuelto error. Lo más habitual: tu proyecto aún no tiene base de datos Firestore o bucket de Storage creados. Créelos en la consola (pasos 1 y 2 de la lista de abajo) y vuelve a ejecutar el script. Las reglas y los índices son independientes: si solo falla Storage, las reglas de Firestore sí se habrán desplegado."
    exit 1
  fi
  ok 'Reglas e índices desplegados.'
fi

step 'Ahora activa esto a mano en la consola de Firebase (2 minutos)'
BASE="https://console.firebase.google.com/project/$PROJECT_ID"
cat <<EOF
1) Base de datos Firestore (solo si no existe todavía):
   $BASE/firestore/data
   Pulsa «Crear base de datos» y elige modo «producción». Si te pregunta,
   la región eu-* va bien para España.

2) Storage (fotos de equipo; si el paso anterior falló por esto):
   $BASE/storage
   Pulsa «Empezar» / «Crear bucket». En plan Spark el espacio gratuito es
   limitado pero suficiente para fotos de equipo. Después repite este script.

3) Registro con correo y contraseña (imprescindible para entrar en la app):
   $BASE/auth/providers
   Habilita «Correo electrónico/contraseña». «Google» es opcional.

4) Protección contra enumeración de correos:
   $BASE/auth/settings
   Activa «Protección contra enumeración de correos electrónicos»
   (Email enumeration protection) en la sección de cuentas.

5) Primer administrador (tú, el dueño del proyecto):
   Ningún ajuste especial: abre la app ya conectada a tu proyecto, crea tu
   cuenta, verifica el correo y crea TU equipo. Al crearlo quedas como
   administrador automáticamente (las reglas solo permiten eso al creador
   en los 5 minutos posteriores a crear el equipo). Después, desde la app
   puedes promover a otros miembros a administradores.
   Si alguna vez te quedas sin administrador en un equipo, entra en la
   consola como dueño del proyecto, ve a Firestore > teamMembers >
   <teamId>_<tuUid> y cambia el campo rol a admin. Solo quien sea dueño
   del proyecto puede hacer eso en la consola; desde la app nadie puede
   autoascenderse.

Tu proyecto en la consola: $BASE
Guía completa paso a paso: README.md, sección «Tu propio MuniPay».
EOF

ok 'Terminado. Abre la app, conecta tu proyecto pegando su configuración y entra con tu cuenta.'
