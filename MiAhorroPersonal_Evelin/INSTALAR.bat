@echo off
setlocal
cd /d "%~dp0"
title Preparar Mi Ahorro Personal
where cabal >nul 2>&1
if errorlevel 1 (
    echo No se encontro Cabal. Comprueba la instalacion de Haskell.
    pause
    exit /b 1
)
cabal update
if errorlevel 1 goto fallo
cabal build mi-ahorro
if errorlevel 1 goto fallo
echo.
echo Compilacion terminada. Ejecuta INICIAR.bat.
pause
exit /b 0
:fallo
echo.
echo Hubo un error. Revisa el mensaje anterior.
pause
exit /b 1
