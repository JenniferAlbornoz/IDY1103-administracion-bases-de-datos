@echo off
setlocal
rem ==================================================================
rem EP3 - IDY1103 - Equipo JF - Script 08 (v2): respaldo completo cifrado con dos copias (3-2-1)
rem Ejecutar en CMD - Las contrasenas las piden mongodump y 7-Zip
rem Detalle: README_scripts_EP3_EQUIPO_JF.txt
rem ==================================================================
set URI=mongodb+srv://ep3-cluster.pmbfsqv.mongodb.net/?authSource=admin
set USR=jealbornoz_db_user
set DB=db_ep3_equipo_jf
set DESTINO=C:\ep3_backups
set COPIA2=%OneDrive%\ep3_backups_copia2
set SZ=C:\Program Files\7-Zip\7z.exe

if not exist "%SZ%" ( echo [FALLA] no se encuentra 7-Zip en "%SZ%" & goto :fin )
if not defined OneDrive ( echo [FALLA] OneDrive no esta configurado & goto :fin )
if not exist "%DESTINO%" mkdir "%DESTINO%"
if not exist "%COPIA2%" mkdir "%COPIA2%"

for /f %%I in ('powershell -NoProfile -Command "Get-Date -Format yyyyMMdd_HHmm"') do set STAMP=%%I
set NOMBRE=backup_ep3_equipoJF_%STAMP%
set ARCHIVO=%DESTINO%\%NOMBRE%.archive.gz
set CIFRADO=%DESTINO%\%NOMBRE%.7z

echo ================================================================
echo  BACKUP EP3 - Equipo JF  (completo, cifrado, 2 copias)
echo  base de datos : %DB%
echo  copia 2       : %CIFRADO%
echo  copia 3       : %COPIA2%\%NOMBRE%.7z
echo ================================================================

echo.
echo [1] respaldo logico con mongodump
echo inicio backup: %date% %time%
mongodump --uri "%URI%" --username %USR% --db %DB% --archive="%ARCHIVO%" --gzip
if errorlevel 1 ( echo [FALLA] mongodump termino con error & goto :fin )
echo fin backup: %date% %time%

echo.
echo [2] huella SHA-256 del respaldo sin cifrar
call :sha256 "%ARCHIVO%"
> "%ARCHIVO%.sha256.txt" echo %HASH%
>> "%ARCHIVO%.sha256.txt" echo %NOMBRE%.archive.gz
echo SHA-256 respaldo: %HASH%
for %%A in ("%ARCHIVO%") do echo tamano          : %%~zA bytes

echo.
echo [3] cifrado AES-256 con 7-Zip (escribe la contrasena de cifrado con cuidado: no pide confirmacion)
"%SZ%" a -t7z -mhe=on -p "%CIFRADO%" "%ARCHIVO%" "%ARCHIVO%.sha256.txt"
if errorlevel 1 ( echo [FALLA] no se pudo cifrar & goto :fin )

echo.
echo [4] prueba del archivo cifrado (hasta 3 intentos)
set INTENTO=0
:probar
set /a INTENTO+=1
echo.
echo intento %INTENTO% de 3: escribe la contrasena de cifrado
"%SZ%" t "%CIFRADO%"
if not errorlevel 1 goto :prueba_ok
if %INTENTO% LSS 3 goto :probar
echo [FALLA] el archivo cifrado no paso la prueba en 3 intentos. NO se borra el original.
goto :fin
:prueba_ok
echo [OK] prueba del archivo cifrado superada en el intento %INTENTO%

echo.
echo [5] se elimina el respaldo SIN cifrar (solo queda la version cifrada)
del "%ARCHIVO%" "%ARCHIVO%.sha256.txt"
call :sha256 "%CIFRADO%"
set HASH1=%HASH%
> "%CIFRADO%.sha256.txt" echo %HASH1%
>> "%CIFRADO%.sha256.txt" echo %NOMBRE%.7z
for %%A in ("%CIFRADO%") do echo tamano cifrado  : %%~zA bytes
echo SHA-256 copia 2 : %HASH1%

echo.
echo [6] segunda copia fuera del equipo (OneDrive)
copy /y "%CIFRADO%" "%COPIA2%\" >nul
copy /y "%CIFRADO%.sha256.txt" "%COPIA2%\" >nul
call :sha256 "%COPIA2%\%NOMBRE%.7z"
echo SHA-256 copia 3 : %HASH%
if /i "%HASH%"=="%HASH1%" ( echo [OK] las dos copias cifradas son identicas ) else ( echo [FALLA] la copia 3 NO coincide )

echo.
echo --- contenido de las dos ubicaciones ---
dir /b "%DESTINO%"
dir /b "%COPIA2%"
echo fin del proceso: %date% %time%

:fin
endlocal
exit /b

:sha256
set "HASH="
for /f "skip=1 delims=" %%H in ('certutil -hashfile "%~1" SHA256') do if not defined HASH set "HASH=%%H"
set "HASH=%HASH: =%"
exit /b
