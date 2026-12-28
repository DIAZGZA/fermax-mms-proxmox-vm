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

rem ============ 0) Exclusion de Windows Defender (evita que borre el MMS) =====
echo [%date% %time%] -- defender exclusion -->> "%LOG%"
powershell -NoProfile -Command "Add-MpPreference -ExclusionPath 'C:\MMS_Setup' -ErrorAction SilentlyContinue" >> "%LOG%" 2>&1
powershell -NoProfile -Command "Add-MpPreference -ExclusionPath 'C:\meet' -ErrorAction SilentlyContinue" >> "%LOG%" 2>&1

rem ============ 0b) Visual C++ Redistributables x86 (los pide el MMS/watchdog)=
echo [%date% %time%] -- vc++ redist x86 -->> "%LOG%"
if exist "%P%\vcredist\vc2008_x86.exe" "%P%\vcredist\vc2008_x86.exe" /q >> "%LOG%" 2>&1
if exist "%P%\vcredist\vc2010_x86.exe" "%P%\vcredist\vc2010_x86.exe" /q /norestart >> "%LOG%" 2>&1
if exist "%P%\vcredist\vc2015_x86.exe" "%P%\vcredist\vc2015_x86.exe" /install /quiet /norestart >> "%LOG%" 2>&1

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
rem  AUTOINSTALA UN despliegue (el primero que encuentre con srv_install.bat).
rem  Los demas quedan copiados en C:\MMS_Setup\mms\ para que el usuario
rem  introduzca cada servidor despues, desde el propio MMS.
echo [%date% %time%] -- mms (autoinstala uno; el resto lo introduces luego) -->> "%LOG%"
set "DONE="
if exist "%P%\mms\srv_install.bat" (
  pushd "%P%\mms" & call srv_install.bat >> "%LOG%" 2>&1 & popd
  set "DONE=%P%\mms"
)
for /d %%d in ("%P%\mms\*") do if not defined DONE if exist "%%~d\srv_install.bat" (
  pushd "%%~d" & call srv_install.bat >> "%LOG%" 2>&1 & popd
  set "DONE=%%~d"
)
if defined DONE ( echo MMS instalado automaticamente desde "!DONE!">> "%LOG%" ) else ( echo No se encontro srv_install.bat de MMS>> "%LOG%" )
echo (Otros despliegues MMS quedan en %P%\mms\ para introducir cada servidor luego.)>> "%LOG%"

echo [%date% %time%] SetupComplete terminado>> "%LOG%"
endlocal
exit /b 0
