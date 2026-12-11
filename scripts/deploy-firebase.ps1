<# 
.SYNOPSIS
  Despliega en TU proyecto de Firebase las reglas de seguridad y los índices
  de MuniPay, y te deja la lista de lo que hay que activar a mano en la consola.

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File .\scripts\deploy-firebase.ps1 -ProjectId mi-equipo-12345

.EXAMPLE
  # Solo ver qué haría, sin desplegar nada:
  powershell -ExecutionPolicy Bypass -File .\scripts\deploy-firebase.ps1 -ProjectId mi-equipo-12345 -WhatIf

.NOTES
  Necesitas: Node.js y la Firebase CLI con sesión iniciada (`firebase login`).
  En el plan gratuito (Spark) la base de datos Firestore y los índices son
  gratis; el Storage puede pedir que crees el bucket en la consola (paso 2).
#>
[CmdletBinding()]
param(
    [string]$ProjectId = $env:FIREBASE_PROJECT_ID,
    [switch]$WhatIf
)

$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Parent $PSScriptRoot

function Write-Step($text) { Write-Host "`n==> $text" -ForegroundColor Cyan }
function Write-Ok($text)   { Write-Host "    OK: $text" -ForegroundColor Green }
function Write-Warn2($text){ Write-Host "    OJO: $text" -ForegroundColor Yellow }

Write-Step 'MuniPay - despliegue de reglas e indices en tu Firebase'

# --- ID del proyecto ------------------------------------------------------
if ([string]::IsNullOrWhiteSpace($ProjectId)) {
    $ProjectId = Read-Host 'Escribe el ID de tu proyecto Firebase (ej. mi-equipo-12345)'
}
if ($ProjectId -notmatch '^[a-z][a-z0-9-]{4,28}[a-z0-9]$') {
    Write-Error "«$ProjectId» no parece un ID de proyecto Firebase válido."
}
Write-Ok "Proyecto destino: $ProjectId"

# --- Firebase CLI instalada y con sesión ----------------------------------
Write-Step 'Comprobando la Firebase CLI'
$firebase = Get-Command firebase -ErrorAction SilentlyContinue
if (-not $firebase) {
    Write-Error @"
No encuentro el comando firebase. Instálalo con:
  npm install -g firebase-tools
y luego inicia sesión con:  firebase login
"@
}
if ($WhatIf) {
    # En modo prueba ni siquiera invocamos el CLI (puede tardar en responder).
    Write-Ok 'firebase encontrado (versión no consultada en modo -WhatIf).'
} else {
    Write-Ok "firebase encontrado ($( & firebase --version))"
}

if (-not $WhatIf) {
    $loginRaw = & firebase login:list 2>$null
    if ($LASTEXITCODE -ne 0 -or [string]::IsNullOrWhiteSpace(($loginRaw -join ''))) {
        Write-Warn2 'No parece que haya sesión iniciada. Abriendo el login en el navegador…'
        & firebase login
        if ($LASTEXITCODE -ne 0) { Write-Error 'El login ha fallado; vuelve a ejecutar el script.' }
    } else {
        Write-Ok 'Sesión de Firebase activa.'
    }
} else {
    Write-Warn2 'Modo -WhatIf: no compruebo la sesión ni despliego nada.'
}

# --- Despliegue ----------------------------------------------------------
$deployArgs = @('deploy', '--only', 'firestore:rules,firestore:indexes,storage', '--project', $ProjectId)
Write-Step "Desplegando: firebase $($deployArgs -join ' ')"
if ($WhatIf) {
    Write-Host "    (WhatIf) Ejecutaría en $repoRoot : firebase $($deployArgs -join ' ')"
} else {
    Push-Location $repoRoot
    try {
        & firebase @deployArgs
        $deployExit = $LASTEXITCODE
    } finally {
        Pop-Location
    }
    if ($deployExit -ne 0) {
        Write-Warn2 @"
El despliegue ha devuelto error. Lo más habitual: tu proyecto aún no tiene
base de datos Firestore o bucket de Storage creados. Créelos en la consola
(pasos 1 y 2 de la lista de abajo) y vuelve a ejecutar este script.
Las reglas y los índices son independientes: si solo falla Storage, las
reglas de Firestore sí se habrán desplegado.
"@
        exit $deployExit
    }
    Write-Ok 'Reglas e índices desplegados.'
}

# --- Lo que hay que activar a mano ----------------------------------------
Write-Step 'Ahora activa esto a mano en la consola de Firebase (2 minutos)'
$base = "https://console.firebase.google.com/project/$ProjectId"
@"
1) Base de datos Firestore (solo si no existe todavía):
   $base/firestore/data
   Pulsa «Crear base de datos» y elige modo «producción». Si te pregunta,
   la región eu-* va bien para España.

2) Storage (fotos de equipo; si el paso anterior falló por esto):
   $base/storage
   Pulsa «Empezar» / «Crear bucket». En plan Spark el espacio gratuito es
   limitado pero suficiente para fotos de equipo. Después repite este script.

3) Registro con correo y contraseña (imprescindible para entrar en la app):
   $base/auth/providers
   Habilita «Correo electrónico/contraseña». «Google» es opcional.

4) Protección contra enumeración de correos:
   $base/auth/settings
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

Tu proyecto en la consola: $base
Guía completa paso a paso: README.md, sección «Tu propio MuniPay».
"@

Write-Ok 'Terminado. Abre la app, conecta tu proyecto pegando su configuración y entra con tu cuenta.'
