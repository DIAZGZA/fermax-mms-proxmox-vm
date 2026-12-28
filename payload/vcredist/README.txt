Visual C++ Redistributables x86 (los necesita el MMS/watchdog).
El build (build-iso.ps1 -Payload) y SetupComplete.cmd los instalan en silencio.

Coloca aqui (nombres exactos):
  vc2008_x86.exe  -> VC++ 2008 SP1 x86   (/q)
  vc2010_x86.exe  -> VC++ 2010 SP1 x86   (/q /norestart)
  vc2015_x86.exe  -> VC++ 2015-2022 x86  (/install /quiet /norestart)

Descargas oficiales Microsoft (x86):
  2015-2022: https://aka.ms/vs/17/release/vc_redist.x86.exe
  2010 SP1 : https://download.microsoft.com/download/1/6/5/165255E7-1014-4D0A-B094-B6A430A6BFFC/vcredist_x86.exe
  2008 SP1 : https://download.microsoft.com/download/5/D/8/5D8C65CB-C849-4025-8E95-C3966CAFD8AE/vcredist_x86.exe

Nota: en Windows x86 solo valen las x86 (las x64 no instalan en 32 bits).
