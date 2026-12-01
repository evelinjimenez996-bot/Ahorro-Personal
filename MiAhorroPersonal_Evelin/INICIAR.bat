@echo off
setlocal
cd /d "%~dp0"
title Mi Ahorro Personal - Haskell
where ghc >nul 2>&1
if errorlevel 1 goto sinhaskell
where cabal >nul 2>&1
if errorlevel 1 goto sinhaskell
echo Compilando y ejecutando Mi Ahorro Personal...
echo Cuando aparezca el mensaje de servidor listo, abre http://localhost:3000
echo Para detener el servidor, presiona Ctrl+C.
echo.
cabal run mi-ahorro
if errorlevel 1 (
    echo.
    echo No se pudo iniciar. Revisa los errores de arriba.
    echo Si faltan paquetes, ejecuta INSTALAR.bat.
    pause
)
exit /b
:sinhaskell
echo No se encontro GHC o Cabal. Comprueba la instalacion de Haskell y reinicia VS Code.
pause
