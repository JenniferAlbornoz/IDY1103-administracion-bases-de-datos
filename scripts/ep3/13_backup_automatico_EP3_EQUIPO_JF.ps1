# ==================================================================
# EP3 · IDY1103 · Equipo JF · Script 13: respaldo automático del servidor espejo
# PowerShell: -Modo Credencial | Instalar | Ejecutar | Estado | Quitar
# Detalle: README_scripts_EP3_EQUIPO_JF.txt
# ==================================================================
param(
  [ValidateSet("Credencial", "Instalar", "Ejecutar", "Estado", "Quitar")]
  [string]$Modo = "Ejecutar",
  [switch]$SimularFallo
)
$ErrorActionPreference = "Stop"

$CFG = @{
  Tools     = "C:\Program Files\MongoDB\Tools\100\bin"
  SevenZip  = "C:\Program Files\7-Zip\7z.exe"
  Uri       = "mongodb://localhost:27020,localhost:27018,localhost:27019/?replicaSet=rs_ep3&authSource=admin"
  Usuario   = "ep3_svc_backup"
  Db        = "db_ep3_equipo_jf"
  Destino   = "C:\ep3_backups\automatico"
  Boveda    = "C:\ep3_boveda"
  Credenciales = "C:\ep3_svc"
  Logs      = "C:\ep3_backups\logs"
  Tarea     = "EP3 respaldo automatico"
  Intentos  = 3
  EsperaSeg = 20
  RetencionDias = 7
}
if ($env:OneDrive) { $CFG.Copia3 = Join-Path $env:OneDrive "ep3_backups_copia2\automatico" } else { $CFG.Copia3 = $null }
if ($SimularFallo) { $CFG.Uri = "mongodb://localhost:27099/?serverSelectionTimeoutMS=3000"; $CFG.EsperaSeg = 5 }

New-Item -ItemType Directory -Force -Path $CFG.Logs | Out-Null
$LogFile = Join-Path $CFG.Logs ("backup_auto_" + (Get-Date -Format "yyyyMMdd") + ".log")

function Log([string]$texto, [string]$nivel = "INFO") {
  $l = "{0}  {1,-6} {2}" -f (Get-Date -Format "yyyy-MM-ddTHH:mm:ss.fffzzz"), $nivel, $texto
  Write-Host $l
  Add-Content -Path $LogFile -Value $l -Encoding UTF8
}

function Guardar-Secreto([string]$archivo, [string]$descripcion) {
  $s1 = Read-Host ("Contraseña de " + $descripcion) -AsSecureString
  $s2 = Read-Host "Repite la contraseña" -AsSecureString
  if ((Texto-Plano $s1) -ne (Texto-Plano $s2)) { throw "las contraseñas de $descripcion no coinciden" }
  if ((Texto-Plano $s1).Length -lt 8) { throw "la contraseña de $descripcion es demasiado corta" }
  $s1 | ConvertFrom-SecureString | Set-Content -Path $archivo -Encoding ASCII
}

function Texto-Plano([Security.SecureString]$s) {
  $b = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($s)
  try { return [Runtime.InteropServices.Marshal]::PtrToStringBSTR($b) } finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($b) }
}

function Leer-Secreto([string]$archivo) {
  if (-not (Test-Path $archivo)) { throw "falta la credencial $archivo (ejecutar -Modo Credencial)" }
  return Texto-Plano (Get-Content -Path $archivo | ConvertTo-SecureString)
}

function Herramienta([string]$exe, [string[]]$argumentos) {
  $ErrorActionPreference = "Continue"
  & $exe @argumentos 2>&1 | ForEach-Object { Log ("    " + $_.ToString()) "SALIDA" }
  if ($LASTEXITCODE -ne 0) { throw ("{0} terminó con código {1}" -f (Split-Path $exe -Leaf), $LASTEXITCODE) }
}

function Con-Reintentos([string]$nombre, [scriptblock]$accion) {
  for ($k = 1; $k -le $CFG.Intentos; $k++) {
    try {
      & $accion
      if ($k -gt 1) { Log ("{0}: correcto en el intento {1} de {2}" -f $nombre, $k, $CFG.Intentos) }
      return
    } catch {
      Log ("{0}: intento {1} de {2} falló: {3}" -f $nombre, $k, $CFG.Intentos, $_.Exception.Message) "AVISO"
      if ($k -lt $CFG.Intentos) { Start-Sleep -Seconds $CFG.EsperaSeg }
    }
  }
  throw ("{0}: se agotaron los {1} intentos" -f $nombre, $CFG.Intentos)
}

function Probar-Conexion([string]$uri) {
  # mongodump puede quedarse esperando indefinidamente si no hay servidor:
  # antes de llamarlo se comprueba que al menos un nodo acepte conexiones (2 s por nodo).
  $nodos = (($uri -replace '^mongodb://', '') -split '/')[0] -split ','
  foreach ($n in $nodos) {
    $p = $n -split ':'
    $c = New-Object System.Net.Sockets.TcpClient
    try { if ($c.ConnectAsync($p[0], [int]$p[1]).Wait(2000) -and $c.Connected) { return } } catch { } finally { $c.Close() }
  }
  throw ("ningún nodo responde en " + ($nodos -join ", "))
}

function Huella([string]$archivo) { return (Get-FileHash -Path $archivo -Algorithm SHA256).Hash.ToLower() }

function Copiar-Verificado([string]$origen, [string]$carpeta, [string]$hash) {
  New-Item -ItemType Directory -Force -Path $carpeta | Out-Null
  $dest = Join-Path $carpeta (Split-Path $origen -Leaf)
  Copy-Item -Path $origen -Destination $dest
  if ((Huella $dest) -ne $hash) { throw "la huella de la copia en $carpeta no coincide" }
  Copy-Item -Path ($origen + ".sha256.txt") -Destination ($dest + ".sha256.txt")
  Log ("copia verificada en {0}" -f $carpeta)
}

switch ($Modo) {

  "Credencial" {
    New-Item -ItemType Directory -Force -Path $CFG.Credenciales | Out-Null
    Guardar-Secreto (Join-Path $CFG.Credenciales "ep3_svc_backup.dpapi") "la cuenta ep3_svc_backup («Servicio»)"
    Guardar-Secreto (Join-Path $CFG.Credenciales "cifrado.dpapi") "cifrado de respaldos («Cifrado»)"
    & icacls $CFG.Credenciales /inheritance:r /grant:r ("{0}:(OI)(CI)F" -f $env:USERNAME) | Out-Null
    Write-Host "[OK] credenciales guardadas con DPAPI en $($CFG.Credenciales) (solo $env:USERNAME puede leerlas)"
    & icacls $CFG.Credenciales
    Get-ChildItem $CFG.Credenciales | Select-Object Name, Length, LastWriteTime | Format-Table -AutoSize
  }

  "Instalar" {
    $accion = New-ScheduledTaskAction -Execute "powershell.exe" `
      -Argument ("-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"{0}`" -Modo Ejecutar" -f $PSCommandPath)
    $disparo = New-ScheduledTaskTrigger -Daily -At "09:00"
    $repeticion = New-ScheduledTaskTrigger -Once -At "09:00" -RepetitionInterval (New-TimeSpan -Minutes 10) -RepetitionDuration (New-TimeSpan -Hours 5)
    $disparo.Repetition = $repeticion.Repetition
    $ajustes = New-ScheduledTaskSettingsSet -StartWhenAvailable -MultipleInstances IgnoreNew -ExecutionTimeLimit (New-TimeSpan -Minutes 9)
    Register-ScheduledTask -TaskName $CFG.Tarea -Action $accion -Trigger $disparo -Settings $ajustes `
      -Description "Respaldo automático del espejo rs_ep3 (Equipo JF, IDY1103 EP3): cada 10 min de 09:00 a 14:00" -Force | Out-Null
    Write-Host "[OK] tarea programada creada: $($CFG.Tarea)"
    $t = Get-ScheduledTask -TaskName $CFG.Tarea
    $t.Triggers | Select-Object StartBoundary, @{n = "Cada"; e = { $_.Repetition.Interval } }, @{n = "Durante"; e = { $_.Repetition.Duration } } | Format-List
    $t.Actions | Select-Object Execute, Arguments | Format-List
  }

  "Estado" {
    $t = Get-ScheduledTask -TaskName $CFG.Tarea -ErrorAction SilentlyContinue
    if (-not $t) { Write-Host "No existe la tarea $($CFG.Tarea)" } else {
      Get-ScheduledTaskInfo -TaskName $CFG.Tarea | Select-Object TaskName, LastRunTime, LastTaskResult, NextRunTime | Format-List
    }
    Write-Host "Últimas líneas del log ($LogFile):"
    if (Test-Path $LogFile) { Get-Content $LogFile -Tail 25 }
  }

  "Quitar" {
    Unregister-ScheduledTask -TaskName $CFG.Tarea -Confirm:$false
    Write-Host "[OK] tarea programada eliminada: $($CFG.Tarea)"
  }

  "Ejecutar" {
    $cfgTmp = $null
    try {
      Log "================ INICIO respaldo automático ================"
      if ($SimularFallo) { Log "PRUEBA: se usa un servidor inexistente para comprobar reintentos y registro de la falla" "AVISO" }
      foreach ($r in @((Join-Path $CFG.Tools "mongodump.exe"), $CFG.SevenZip)) { if (-not (Test-Path $r)) { throw "no se encuentra $r" } }
      New-Item -ItemType Directory -Force -Path $CFG.Destino | Out-Null
      $libre = (Get-PSDrive -Name C).Free
      if ($libre -lt 1GB) { throw ("espacio libre insuficiente en C: ({0:N1} GB)" -f ($libre / 1GB)) }

      $clave = Leer-Secreto (Join-Path $CFG.Credenciales "ep3_svc_backup.dpapi")
      $cifra = Leer-Secreto (Join-Path $CFG.Credenciales "cifrado.dpapi")
      $cfgTmp = Join-Path $env:TEMP ("ep3_auto_" + [guid]::NewGuid().ToString("N") + ".yaml")
      Set-Content -Path $cfgTmp -Value ("password: '" + $clave.Replace("'", "''") + "'") -Encoding ASCII

      $nombre = "auto_ep3_equipoJF_" + (Get-Date -Format "yyyyMMdd_HHmm")
      $archivo = Join-Path $CFG.Destino ($nombre + ".archive.gz")
      $cifrado = Join-Path $CFG.Destino ($nombre + ".7z")

      Log ("[1] mongodump de {0} como {1}" -f $CFG.Db, $CFG.Usuario)
      Con-Reintentos "mongodump" {
        Probar-Conexion $CFG.Uri
        Herramienta (Join-Path $CFG.Tools "mongodump.exe") @("--uri", $CFG.Uri, "--username", $CFG.Usuario, "--config", $cfgTmp,
                                                            "--db", $CFG.Db, "--archive=$archivo", "--gzip")
      }
      $h1 = Huella $archivo
      Set-Content -Path ($archivo + ".sha256.txt") -Value @($h1, (Split-Path $archivo -Leaf)) -Encoding ASCII
      Log ("[2] SHA-256 del respaldo: {0}  ({1:N0} bytes)" -f $h1, (Get-Item $archivo).Length)

      Log "[3] cifrado AES-256 con nombres cifrados (7-Zip)"
      Con-Reintentos "cifrado" { Herramienta $CFG.SevenZip @("a", "-t7z", "-mhe=on", "-p$cifra", "-bso0", "-bsp0", $cifrado, $archivo, ($archivo + ".sha256.txt")) }
      Con-Reintentos "prueba del archivo cifrado" { Herramienta $CFG.SevenZip @("t", "-p$cifra", "-bso0", "-bsp0", $cifrado) }
      Remove-Item -Path $archivo, ($archivo + ".sha256.txt") -Force
      $h2 = Huella $cifrado
      Set-Content -Path ($cifrado + ".sha256.txt") -Value $h2 -Encoding ASCII
      Log ("[4] archivo cifrado probado; original sin cifrar borrado. SHA-256 .7z: {0}" -f $h2)

      Log "[5] copias verificadas"
      Con-Reintentos "copia a la bóveda" { Copiar-Verificado $cifrado $CFG.Boveda $h2 }
      if ($CFG.Copia3) { Con-Reintentos "copia a OneDrive" { Copiar-Verificado $cifrado $CFG.Copia3 $h2 } }
      else { Log "OneDrive no está configurado: falta la copia 3" "AVISO" }

      $viejos = @(Get-ChildItem -Path $CFG.Destino -Filter "auto_ep3_equipoJF_*" | Where-Object { $_.LastWriteTime -lt (Get-Date).AddDays(-$CFG.RetencionDias) })
      if ($viejos.Count -gt 0) { $viejos | Remove-Item -Force }
      Log ("[6] retención: {0} archivo(s) de más de {1} días eliminados de {2} (la bóveda no se toca)" -f $viejos.Count, $CFG.RetencionDias, $CFG.Destino)
      Log ("================ FIN OK: {0} ================" -f (Split-Path $cifrado -Leaf))
      $codigo = 0
    } catch {
      Log ("FALLA: " + $_.Exception.Message) "ERROR"
      Log "================ FIN CON ERROR (revisar el log; el último respaldo correcto sigue disponible) ================" "ERROR"
      $codigo = 1
    } finally {
      if ($cfgTmp -and (Test-Path $cfgTmp)) { Remove-Item $cfgTmp -Force }
      if ($archivo -and (Test-Path $archivo) -and (Test-Path $cifrado)) { Remove-Item $archivo -Force -ErrorAction SilentlyContinue }
    }
    exit $codigo
  }
}
