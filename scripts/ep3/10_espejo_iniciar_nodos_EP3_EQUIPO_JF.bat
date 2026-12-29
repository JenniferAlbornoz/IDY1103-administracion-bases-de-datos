@echo off
setlocal
rem ==================================================================
rem EP3 - IDY1103 - Equipo JF - Script 10: inicio del replica set local rs_ep3 con keyFile
rem Ejecutar en CMD - Sin parametro inicia los 3 nodos; con n1, n2 o n3 inicia uno
rem Detalle: README_scripts_EP3_EQUIPO_JF.txt
rem ==================================================================
set MONGOD=C:\Program Files\MongoDB\Server\8.0\bin\mongod.exe
set BASE=C:\ep3_rs
set KEY=%BASE%\keyfile\ep3.key

if not exist "%MONGOD%" (
  echo [FALLA] no se encuentra mongod en "%MONGOD%"
  goto :fin
)

if not exist "%BASE%\keyfile" mkdir "%BASE%\keyfile"
if exist "%KEY%" (
  echo [OK] keyFile existente: %KEY%
) else (
  powershell -NoProfile -Command "$b = New-Object byte[] 756; [Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($b); [IO.File]::WriteAllText('%KEY%', [Convert]::ToBase64String($b))"
  icacls "%KEY%" /inheritance:r /grant:r "%USERNAME%:R" >nul
  echo [OK] keyFile creado y restringido a %USERNAME%: %KEY%
)

echo inicio: %date% %time%
if "%~1"=="" (
  call :iniciar n1 27020
  call :iniciar n2 27018
  call :iniciar n3 27019
) else (
  if /i "%~1"=="n1" call :iniciar n1 27020
  if /i "%~1"=="n2" call :iniciar n2 27018
  if /i "%~1"=="n3" call :iniciar n3 27019
)
echo.
echo Espera unos 10 segundos antes de conectarte con mongosh.
echo Las ventanas minimizadas "rs_ep3 nX" son los nodos: NO las cierres.
goto :fin

:iniciar
start "rs_ep3 %1 puerto %2" /min "%MONGOD%" --replSet rs_ep3 --port %2 --dbpath %BASE%\%1 --bind_ip localhost --logpath %BASE%\%1\mongod.log --logappend --keyFile "%KEY%"
echo [OK] nodo %1 iniciado en el puerto %2  (%time%)
exit /b

:fin
endlocal
