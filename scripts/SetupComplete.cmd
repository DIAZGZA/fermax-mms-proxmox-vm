@echo off
rem ============================================================================
rem  Auto-instalacion del MMS tras instalar Windows (lo ejecuta Windows Setup al
rem  terminar, como SYSTEM). Los ficheros vienen en C:\MMS_Setup (desde payload\).
rem  Tolerante: si falta algo, lo salta. Registro en C:\MMS_Setup\setup.log.
rem  Los modificadores silenciosos dependen de CADA instalador: ajusta si hace falta.
rem ============================================================================
setlocal enableextensions enabledelayedexpansion
set "P=C:\MMS_Setup"
set "LOG=%P%\setup.log"
if not exist "%P%" goto :eof
echo [%date% %time%] SetupComplete iniciado> "%LOG%"

set "OVPN=%ProgramFiles%\OpenVPN"
set "OVPNX=%ProgramFiles(x86)%\OpenVPN"

rem ============ 1) Driver del dongle (Sentinel / HASP) ========================
echo [%date% %time%] -- dongle -->> "%LOG%"
rem descomprime el zip del Sentinel Run-time si lo hay
for %%z in ("%P%\dongle\*.zip") do powershell -NoProfile -Command "Expand-Archive -Force -LiteralPath '%%~z' -DestinationPath '%P%\dongle\rte'" >> "%LOG%" 2>&1
rem instaladores habituales del Run-time (HASPUserSetup.exe / haspdinst.exe)
for /r "%P%\dongle" %%f in (*.exe) do (
  echo %%~nxf| findstr /I "HASPUserSetup">nul && call "%%~f" /S >> "%LOG%" 2>&1
  echo %%~nxf| findstr /I "haspdinst">nul && call "%%~f" -i -nomsg >> "%LOG%" 2>&1
)
for %%f in ("%P%\dongle\*.msi") do msiexec /i "%%~f" /qn /norestart >> "%LOG%" 2>&1

rem ============ 2) OpenVPN (cliente + servidor; servicio en MANUAL) ===========
echo [%date% %time%] -- openvpn -->> "%LOG%"
for %%f in ("%P%\openvpn\*.msi") do msiexec /i "%%~f" /qn /norestart ADDLOCAL=ALL >> "%LOG%" 2>&1
for %%f in ("%P%\openvpn\*.exe") do call "%%~f" /S >> "%LOG%" 2>&1
if not exist "%OVPN%\config" if exist "%OVPNX%\config" set "OVPN=%OVPNX%"
if exist "%P%\openvpn\client" xcopy "%P%\openvpn\client\*" "%OVPN%\config\" /E /I /Y >> "%LOG%" 2>&1
if exist "%P%\openvpn\server" xcopy "%P%\openvpn\server\*" "%OVPN%\config\" /E /I /Y >> "%LOG%" 2>&1
rem arranque MANUAL: tu activas cliente o servidor segun toque
sc config OpenVPNService start= demand >> "%LOG%" 2>&1
sc config OpenVPNServiceInteractive start= demand >> "%LOG%" 2>&1

rem ============ 3) MMS (Software de Gestion MEET) =============================
rem  Si hay UN solo despliegue con srv_install.bat, lo instala. Si hay VARIOS
rem  (p. ej. CP_Torreblanca y Torreblanca50) NO autoinstala, para no chocar
rem  (mismo servicio/MySQL/puertos): ejecutas a mano el que quieras.
echo [%date% %time%] -- mms -->> "%LOG%"
set "N=0"
set "ONE="
if exist "%P%\mms\srv_install.bat" ( set /a N+=1 & set "ONE=%P%\mms" )
for /d %%d in ("%P%\mms\*") do if exist "%%~d\srv_install.bat" ( set /a N+=1 & set "ONE=%%~d" )
if "!N!"=="1" (
  pushd "!ONE!" & call srv_install.bat >> "%LOG%" 2>&1 & popd
  echo MMS instalado desde !ONE!>> "%LOG%"
) else (
  echo [!N! despliegues MMS] No autoinstalado para no chocar. Ejecuta a mano el srv_install.bat que quieras:>> "%LOG%"
  for /d %%d in ("%P%\mms\*") do if exist "%%~d\srv_install.bat" echo    "%%~d\srv_install.bat">> "%LOG%"
)

echo [%date% %time%] SetupComplete terminado>> "%LOG%"
endlocal
exit /b 0
