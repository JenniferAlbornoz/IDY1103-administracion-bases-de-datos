@echo off
setlocal
rem ==================================================================
rem EP3 - IDY1103 - Equipo JF - Script 14: boveda de respaldos protegida contra borrado
rem Ejecutar en CMD
rem Detalle: README_scripts_EP3_EQUIPO_JF.txt
rem ==================================================================
set BOVEDA=C:\ep3_boveda
set CONTROL=%BOVEDA%\control_boveda.txt

if /i "%~1"=="liberar" goto :liberar

echo ================================================================
echo  BOVEDA DE RESPALDOS - %BOVEDA%
echo ================================================================
if not exist "%BOVEDA%" mkdir "%BOVEDA%"

echo.
echo [1] permisos de la boveda
icacls "%BOVEDA%" /inheritance:r >nul
icacls "%BOVEDA%" /grant:r "%USERNAME%:(OI)(CI)(RX)" >nul
icacls "%BOVEDA%" /grant "%USERNAME%:(WD,AD,WA,WEA)" >nul
icacls "%BOVEDA%" /grant "SYSTEM:(OI)(CI)F" >nul
icacls "%BOVEDA%"

echo.
echo [2] prueba de la proteccion
if not exist "%CONTROL%" (
  > "%CONTROL%" echo archivo de control de la boveda - %date% %time%
)
if exist "%CONTROL%" ( echo [OK] se puede AGREGAR un archivo nuevo ) else ( echo [FALLA] no se pudo crear el archivo de control & goto :fin )

>> "%CONTROL%" echo intento de modificacion 2>nul
findstr /c:"intento de modificacion" "%CONTROL%" >nul
if errorlevel 1 ( echo [OK] MODIFICAR un archivo existente: acceso denegado ) else ( echo [FALLA] se pudo modificar el archivo )

del /f /q "%CONTROL%" 2>nul
if exist "%CONTROL%" ( echo [OK] BORRAR un archivo existente: acceso denegado ) else ( echo [FALLA] se pudo borrar el archivo )

echo.
echo [3] copia del ultimo respaldo cifrado de Atlas en la boveda
set "ULT="
for /f "delims=" %%F in ('dir /b /o-d "C:\ep3_backups\backup_ep3_equipoJF_*.7z" 2^>nul') do if not defined ULT set "ULT=%%F"
if not defined ULT ( echo [AVISO] no hay respaldos en C:\ep3_backups ) else (
  if exist "%BOVEDA%\%ULT%" ( echo [OK] %ULT% ya esta en la boveda ) else (
    copy "C:\ep3_backups\%ULT%" "%BOVEDA%" >nul
    copy "C:\ep3_backups\%ULT%.sha256.txt" "%BOVEDA%" >nul
    if exist "%BOVEDA%\%ULT%" ( echo [OK] %ULT% copiado a la boveda ) else ( echo [FALLA] no se pudo copiar %ULT% )
  )
)

echo.
echo contenido de la boveda:
dir /a-d "%BOVEDA%"
goto :fin

:liberar
echo devolviendo permisos normales a %BOVEDA% ...
icacls "%BOVEDA%" /reset /t /c
echo [OK] permisos heredados restablecidos

:fin
endlocal
exit /b
