@echo off
rem ============================================================================
rem  Auto-instalacion del MMS tras instalar Windows (lo ejecuta Windows Setup
rem  al terminar, como SYSTEM). Los ficheros vienen en C:\MMS_Setup (payload\).
rem  Tolerante: si falta algo, lo salta. Registro en C:\MMS_Setup\setup.log.
rem  Los modificadores silenciosos dependen de CADA instalador: ajusta si hace falta.
rem ============================================================================
setlocal enableextensions
set "P=C:\MMS_Setup"
set "LOG=%P%\setup.log"
if not exist "%P%" goto :eof
echo [%date% %time%] SetupComplete iniciado> "%LOG%"

rem --- localizar carpeta de OpenVPN (fuera de bloques if por los parentesis) ---
set "OVPN=%ProgramFiles%\OpenVPN"
set "OVPNX=%ProgramFiles(x86)%\OpenVPN"

rem ============ 1) Driver del dongle (HASP / Sentinel) ========================
echo [%date% %time%] -- dongle -->> "%LOG%"
for %%f in ("%P%\dongle\*.msi") do msiexec /i "%%~f" /qn /norestart >> "%LOG%" 2>&1
for %%f in ("%P%\dongle\*.exe") do call "%%~f" /S >> "%LOG%" 2>&1

rem ============ 2) OpenVPN (cliente + servidor; servicio en manual) ===========
echo [%date% %time%] -- openvpn -->> "%LOG%"
for %%f in ("%P%\openvpn\*.msi") do msiexec /i "%%~f" /qn /norestart ADDLOCAL=ALL >> "%LOG%" 2>&1
for %%f in ("%P%\openvpn\*.exe") do call "%%~f" /S >> "%LOG%" 2>&1
if not exist "%OVPN%\config" if exist "%OVPNX%\config" set "OVPN=%OVPNX%"
if exist "%P%\openvpn\client" xcopy "%P%\openvpn\client\*" "%OVPN%\config\" /E /I /Y >> "%LOG%" 2>&1
if exist "%P%\openvpn\server" xcopy "%P%\openvpn\server\*" "%OVPN%\config\" /E /I /Y >> "%LOG%" 2>&1
rem servicio en arranque MANUAL: tu activas cliente o servidor segun toque
sc config OpenVPNService start= demand >> "%LOG%" 2>&1
sc config OpenVPNServiceInteractive start= demand >> "%LOG%" 2>&1

rem ============ 3) MMS (Software de Gestion MEET) =============================
echo [%date% %time%] -- mms -->> "%LOG%"
if exist "%P%\mms\srv_install.bat" goto :mms_bat
for %%f in ("%P%\mms\*.msi") do msiexec /i "%%~f" /qn /norestart >> "%LOG%" 2>&1
for %%f in ("%P%\mms\setup*.exe") do call "%%~f" /S >> "%LOG%" 2>&1
for %%f in ("%P%\mms\*install*.exe") do call "%%~f" /S >> "%LOG%" 2>&1
goto :mms_done
:mms_bat
pushd "%P%\mms"
call srv_install.bat >> "%LOG%" 2>&1
popd
:mms_done

echo [%date% %time%] SetupComplete terminado>> "%LOG%"
endlocal
exit /b 0
