@echo off
setlocal EnableDelayedExpansion
rem ==================================================================
rem EP3 - IDY1103 - Equipo JF - Script 09 (v3): prueba de restauracion en db_ep3_restore_prueba
rem Ejecutar en CMD - Parametros opcionales: copia2 o simular_dano
rem Detalle: README_scripts_EP3_EQUIPO_JF.txt
rem ==================================================================
set URI=mongodb+srv://ep3-cluster.pmbfsqv.mongodb.net/?authSource=admin
set USR=jealbornoz_db_user
set ORIGEN_DB=db_ep3_equipo_jf
set DESTINO_DB=db_ep3_restore_prueba
set SZ=C:\Program Files\7-Zip\7z.exe
set COPIA2=C:\ep3_backups
set COPIA3=%OneDrive%\ep3_backups_copia2
set BOVEDA=C:\ep3_boveda
set TMPD=%TEMP%\ep3_restore_tmp
set PRUEBA=%TEMP%\ep3_prueba_dano
set INTENTOS=3
set ESPERA=30

for /f %%I in ('powershell -NoProfile -Command "Get-Date -Format yyyyMMdd_HHmmss"') do set STAMP=%%I
if not exist "C:\ep3_backups\logs" mkdir "C:\ep3_backups\logs"
set LOG=C:\ep3_backups\logs\restore_%STAMP%.log

set "FUENTES="%COPIA2%" "%COPIA3%" "%BOVEDA%""
if /i "%~1"=="copia2" set "FUENTES="%COPIA3%" "%BOVEDA%" "%COPIA2%""

call :log "================================================================"
call :log " RESTORE DE PRUEBA EP3 - Equipo JF   (log: %LOG%)"
call :log " origen: %ORIGEN_DB%   destino: %DESTINO_DB%"
call :log "================================================================"

rem nombre del respaldo mas reciente (se busca en la copia 2; si no esta, en las otras)
set "BKP="
for %%D in (%FUENTES%) do if not defined BKP for /f "delims=" %%F in ('dir /b /o-d "%%~D\backup_ep3_equipoJF_*.7z" 2^>nul') do if not defined BKP set "BKP=%%~nF"
if not defined BKP ( call :log "[FALLA] no hay respaldos cifrados en ninguna copia" & goto :fin )
call :log "respaldo: %BKP%.7z"

if /i "%~1"=="simular_dano" (
  call :log "PRUEBA simular_dano: la copia 2 se reemplaza por una copia TEMPORAL alterada en 1 byte (el original no se toca)"
  if exist "%PRUEBA%" rmdir /s /q "%PRUEBA%"
  mkdir "%PRUEBA%"
  copy /y "%COPIA2%\%BKP%.7z" "%PRUEBA%\" >nul
  copy /y "%COPIA2%\%BKP%.7z.sha256.txt" "%PRUEBA%\" >nul
  powershell -NoProfile -Command "Add-Content -Path '%PRUEBA%\%BKP%.7z' -Value ([byte[]](0)) -Encoding Byte"
  set "FUENTES="%PRUEBA%" "%COPIA3%" "%BOVEDA%""
)

echo.
call :log "[1] busqueda de una copia integra"
set "CIFRADO="
for %%D in (%FUENTES%) do if not defined CIFRADO call :probar_copia "%%~D"
if not defined CIFRADO ( call :log "[FALLA] ninguna copia esta integra. NO se restaura. Escalar: Plan B (seccion 10.6 del informe)" & goto :limpiar )
call :log "[OK] se usara: !CIFRADO!"

echo.
call :log "[2] descifrado en carpeta temporal (escribe la contrasena de cifrado)"
set OKX=0
for /l %%N in (1,1,%INTENTOS%) do if !OKX!==0 (
  if exist "%TMPD%" rmdir /s /q "%TMPD%"
  "%SZ%" x "!CIFRADO!" -o"%TMPD%" -y -bso0 -bsp0
  if errorlevel 1 ( call :log "[REINTENTO] descifrado: intento %%N de %INTENTOS% fallo" ) else ( set OKX=1 )
)
if !OKX!==0 ( call :log "[FALLA] no se pudo descifrar tras %INTENTOS% intentos" & goto :limpiar )
call :log "[OK] descifrado"

echo.
call :log "[3] integridad del respaldo interno"
set ARCHIVO=%TMPD%\%BKP%.archive.gz
set /p GUARDADO=<"%ARCHIVO%.sha256.txt"
call :sha256 "%ARCHIVO%"
call :log "SHA-256 guardado : !GUARDADO!"
call :log "SHA-256 calculado: !HASH!"
if /i not "!HASH!"=="!GUARDADO!" ( call :log "[FALLA] el respaldo interno NO coincide. NO se restaura." & goto :limpiar )
call :log "[OK] respaldo interno integro"

echo.
call :log "[4] restauracion en base alternativa (escribe la contrasena de Atlas una vez)"
set CFGF=%TEMP%\ep3_cfg_%RANDOM%%RANDOM%.yaml
powershell -NoProfile -Command "$s = Read-Host 'Contrasena de Atlas' -AsSecureString; $b = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($s); $t = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($b); [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($b); Set-Content -Path '%CFGF%' -Value (\"password: '\" + $t.Replace(\"'\", \"''\") + \"'\") -Encoding ASCII"
set OKR=0
for /l %%N in (1,1,%INTENTOS%) do if !OKR!==0 (
  call :log "inicio restore (intento %%N de %INTENTOS%): !date! !time!"
  mongorestore --uri "%URI%" --username %USR% --config "%CFGF%" --archive="%ARCHIVO%" --gzip --nsInclude "%ORIGEN_DB%.*" --nsFrom "%ORIGEN_DB%.*" --nsTo "%DESTINO_DB%.*" --drop
  if errorlevel 1 (
    call :log "[REINTENTO] mongorestore: intento %%N de %INTENTOS% fallo"
    if %%N LSS %INTENTOS% timeout /t %ESPERA% /nobreak >nul
  ) else ( set OKR=1 )
)
if exist "%CFGF%" del /f /q "%CFGF%"
if !OKR!==0 ( call :log "[FALLA] mongorestore fallo %INTENTOS% veces. Revisar conexion/credencial y repetir; la BD alterna se recrea con --drop" & goto :limpiar )
call :log "fin restore: !date! !time!"
call :log "[OK] restauracion terminada. Siguiente paso: 09b_verificacion_restore_EP3_EQUIPO_JF.js en mongosh"

:limpiar
echo.
call :log "[5] limpieza"
if exist "%TMPD%" rmdir /s /q "%TMPD%"
if exist "%PRUEBA%" rmdir /s /q "%PRUEBA%"
if not exist "%TMPD%" call :log "[OK] no quedan datos sin cifrar en disco"

:fin
call :log "registro guardado en %LOG%"
endlocal
exit /b

:probar_copia
set "C=%~1\%BKP%.7z"
if not exist "%C%" ( call :log "  [NO DISPONIBLE] %C%" & exit /b )
if not exist "%C%.sha256.txt" ( call :log "  [SIN HUELLA] %C%" & exit /b )
set /p G=<"%C%.sha256.txt"
call :sha256 "%C%"
if /i "!HASH!"=="!G!" (
  call :log "  [INTEGRA] %C%"
  set "CIFRADO=%C%"
) else (
  call :log "  [DANADA] %C%  guardado !G:~0,16!... calculado !HASH:~0,16!... se prueba la siguiente copia"
)
exit /b

:sha256
set "HASH="
for /f "skip=1 delims=" %%H in ('certutil -hashfile "%~1" SHA256') do if not defined HASH set "HASH=%%H"
set "HASH=%HASH: =%"
exit /b

:log
echo %~1
>> "%LOG%" echo %date% %time%  %~1
exit /b
