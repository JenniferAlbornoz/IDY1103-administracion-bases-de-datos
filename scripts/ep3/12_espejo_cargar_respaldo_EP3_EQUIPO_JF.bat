@echo off
setlocal
rem ==================================================================
rem EP3 - IDY1103 - Equipo JF - Script 12: carga del servidor espejo con el ultimo respaldo cifrado
rem Ejecutar en CMD - Las contrasenas de 7-Zip y de ep3_admin_local se piden al ejecutar
rem Detalle: README_scripts_EP3_EQUIPO_JF.txt
rem ==================================================================
set URI=mongodb://localhost:27020,localhost:27018,localhost:27019/?replicaSet=rs_ep3^&authSource=admin
set USR=ep3_admin_local
set DB=db_ep3_equipo_jf
set SZ=C:\Program Files\7-Zip\7z.exe
set ORIGEN=C:\ep3_backups
set TMPD=%TEMP%\ep3_espejo_tmp

set "BKP="
for /f "delims=" %%F in ('dir /b /o-d "%ORIGEN%\backup_ep3_equipoJF_*.7z" 2^>nul') do if not defined BKP set "BKP=%%~nF"
if not defined BKP ( echo [FALLA] no hay respaldos cifrados en %ORIGEN% & goto :fin )
set CIFRADO=%ORIGEN%\%BKP%.7z

echo ================================================================
echo  CARGA DEL SERVIDOR ESPEJO - EP3 Equipo JF
echo  respaldo : %CIFRADO%
echo  destino  : replica set local rs_ep3 / %DB%
echo ================================================================

echo.
echo [1] integridad del archivo cifrado
set /p GUARDADO=<"%CIFRADO%.sha256.txt"
call :sha256 "%CIFRADO%"
echo SHA-256 guardado : %GUARDADO%
echo SHA-256 calculado: %HASH%
if /i not "%HASH%"=="%GUARDADO%" ( echo [FALLA] archivo alterado o danado. NO se carga. & goto :fin )
echo [OK] archivo cifrado integro

echo.
echo [2] descifrado en carpeta temporal (escribe la contrasena de cifrado)
if exist "%TMPD%" rmdir /s /q "%TMPD%"
"%SZ%" x "%CIFRADO%" -o"%TMPD%" -y
if errorlevel 1 ( echo [FALLA] no se pudo descifrar & goto :limpiar )

echo.
echo [3] integridad del respaldo interno
set ARCHIVO=%TMPD%\%BKP%.archive.gz
set /p GUARDADO=<"%ARCHIVO%.sha256.txt"
call :sha256 "%ARCHIVO%"
echo SHA-256 guardado : %GUARDADO%
echo SHA-256 calculado: %HASH%
if /i not "%HASH%"=="%GUARDADO%" ( echo [FALLA] respaldo interno alterado. NO se carga. & goto :limpiar )
echo [OK] respaldo interno integro

echo.
echo [4] carga en el espejo (escribe la contrasena de ep3_admin_local)
echo inicio carga: %date% %time%
mongorestore --uri "%URI%" --username %USR% --archive="%ARCHIVO%" --gzip --nsInclude "%DB%.*" --drop
if errorlevel 1 ( echo [FALLA] mongorestore termino con error & goto :limpiar )
echo fin carga: %date% %time%

:limpiar
echo.
echo [5] se borra la copia descifrada temporal
if exist "%TMPD%" rmdir /s /q "%TMPD%"
if not exist "%TMPD%" echo [OK] no quedan datos sin cifrar en disco

:fin
endlocal
exit /b

:sha256
set "HASH="
for /f "skip=1 delims=" %%H in ('certutil -hashfile "%~1" SHA256') do if not defined HASH set "HASH=%%H"
set "HASH=%HASH: =%"
exit /b
