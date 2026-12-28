<#
.SYNOPSIS
  Crea una Win10 x86 personalizada para la VM del MMS: inyecta los drivers VirtIO
  dentro de la ISO (para que el instalador vea el disco virtio-scsi) y, opcionalmente,
  añade un autounattend.xml para instalación MÍNIMA y desatendida.

.DESCRIPCIÓN
  No se distribuye Windows: parte de TU ISO oficial de Windows 10 x86 (32 bits) y de
  la ISO 'virtio-win' (drivers libres de Red Hat). El resultado es una ISO nueva,
  arrancable, con los drivers ya dentro (no hace falta un 2º CD en Proxmox).

.REQUISITOS (en este PC Windows, como Administrador)
  - DISM (viene con Windows).
  - oscdimg.exe (Windows ADK -> "Deployment Tools"). El script lo busca en las rutas
    típicas del ADK; si no está, instálalo:
    https://learn.microsoft.com/windows-hardware/get-started/adk-install
  - Tu ISO de Windows 10 x86  ->  https://www.microsoft.com/es-es/software-download/windows10 (Arquitectura 32 bits)
  - ISO virtio-win -> https://fedorapeople.org/groups/virt/virtio-win/direct-downloads/stable-virtio/virtio-win.iso

.EJEMPLO
  # Solo VirtIO + instalación mínima:
  .\build-iso.ps1 -SourceIso C:\isos\Win10_x86.iso -VirtioIso C:\isos\virtio-win.iso -Unattended

  # Todo auto: VirtIO + instalación mínima + MMS/dongle/OpenVPN (deja los ficheros en payload\):
  .\build-iso.ps1 -SourceIso C:\isos\Win10_x86.iso -VirtioIso C:\isos\virtio-win.iso -Unattended -Payload
#>
[CmdletBinding()]
param(
  [Parameter(Mandatory=$true)][string]$SourceIso,
  [Parameter(Mandatory=$true)][string]$VirtioIso,
  [string]$OutIso = "$PSScriptRoot\Win10_x86_MMS.iso",
  [string]$Work = "$env:TEMP\mms_iso",
  [switch]$Unattended,                         # copia autounattend.xml a la raíz
  [switch]$Payload,                             # inyecta payload/ ($OEM$) + auto-instalación
  [string]$PayloadDir = "$PSScriptRoot\payload",
  [string]$ImageName = ""                       # edición de install.wim (vacío = todas)
)

$ErrorActionPreference = "Stop"
function Info($m){ Write-Host ">> $m" -ForegroundColor Cyan }

if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
  throw "Ejecuta PowerShell COMO ADMINISTRADOR (DISM monta imágenes)."
}

# localizar oscdimg (busqueda recursiva: vale con o sin carpeta de version,
# y en Program Files / Program Files (x86); prefiere amd64)
$adkRoots = @(
  "C:\Program Files (x86)\Windows Kits\10\Assessment and Deployment Kit\Deployment Tools",
  "C:\Program Files\Windows Kits\10\Assessment and Deployment Kit\Deployment Tools"
) | Where-Object { Test-Path $_ }
$oscdimg = $adkRoots | ForEach-Object { Get-ChildItem $_ -Recurse -Filter oscdimg.exe -ErrorAction SilentlyContinue } |
  Sort-Object { $_.FullName -notmatch '\\amd64\\' } | Select-Object -First 1
if (-not $oscdimg) { throw "No encuentro oscdimg.exe. Instala el Windows ADK (Deployment Tools)." }
Info "oscdimg: $($oscdimg.FullName)"

# preparar carpetas
if (Test-Path $Work) { Remove-Item $Work -Recurse -Force }
$iso = Join-Path $Work "iso"; $mnt = Join-Path $Work "mnt"
New-Item -ItemType Directory -Force -Path $iso,$mnt | Out-Null

# montar y copiar la ISO de Windows
Info "Montando ISO de Windows..."
$srcMount = Mount-DiskImage -ImagePath (Resolve-Path $SourceIso) -PassThru
$srcDrive = ($srcMount | Get-Volume).DriveLetter + ":"
Info "Copiando contenido de $srcDrive a $iso ..."
Copy-Item "$srcDrive\*" $iso -Recurse -Force
Dismount-DiskImage -ImagePath (Resolve-Path $SourceIso) | Out-Null
Set-ItemProperty "$iso\sources\*.wim" -Name IsReadOnly -Value $false -ErrorAction SilentlyContinue

# montar virtio y reunir carpetas de drivers w10\x86
Info "Montando virtio-win..."
$vMount = Mount-DiskImage -ImagePath (Resolve-Path $VirtioIso) -PassThru
$vDrive = ($vMount | Get-Volume).DriveLetter + ":"
$driverDirs = Get-ChildItem "$vDrive" -Directory | ForEach-Object {
  $p = Join-Path $_.FullName "w10\x86"; if (Test-Path $p) { $p }
}
Info ("Drivers VirtIO x86 encontrados: " + ($driverDirs.Count))

function Add-Drivers($wim, $index) {
  Info "Inyectando drivers en $([IO.Path]::GetFileName($wim)) (índice $index)..."
  dism /Mount-Wim /WimFile:"$wim" /Index:$index /MountDir:"$mnt" | Out-Null
  foreach ($d in $driverDirs) { dism /Image:"$mnt" /Add-Driver /Driver:"$d" /Recurse /ForceUnsigned | Out-Null }
  dism /Unmount-Wim /MountDir:"$mnt" /Commit | Out-Null
}

# boot.wim: índice 2 = programa de instalación (necesita ver el disco virtio)
$bootWim = "$iso\sources\boot.wim"
Add-Drivers $bootWim 2

# install.wim: la(s) edición(es)
$instWim = "$iso\sources\install.wim"
if (Test-Path $instWim) {
  $indexes = @()
  if ($ImageName) {
    $indexes = (dism /Get-WimInfo /WimFile:"$instWim" | Select-String "Índice|Index" | ForEach-Object { ($_ -split ":")[1].Trim() })
  } else {
    $info = dism /Get-WimInfo /WimFile:"$instWim"
    $indexes = ($info | Select-String '^\s*(Índice|Index)\s*:\s*(\d+)' | ForEach-Object { $_.Matches[0].Groups[2].Value })
  }
  foreach ($ix in $indexes) { Add-Drivers $instWim $ix }
} elseif (Test-Path "$iso\sources\install.esd") {
  Write-Warning "La ISO usa install.ESD (no install.wim): los drivers VirtIO van solo en boot.wim."
  Write-Warning "El DISCO virtio-scsi se vera y el SO arrancara, pero la RED virtio no tendra driver."
  Write-Warning "En la VM usa NIC e1000 (driver integrado), o instala NetKVM dentro de Windows."
} else {
  Write-Warning "No encuentro install.wim ni install.esd en sources\. Reviso la ISO de origen."
}

Dismount-DiskImage -ImagePath (Resolve-Path $VirtioIso) | Out-Null

# autounattend opcional
if ($Unattended) {
  if (Test-Path "$PSScriptRoot\autounattend.xml") {
    Copy-Item "$PSScriptRoot\autounattend.xml" "$iso\autounattend.xml" -Force
    Info "autounattend.xml añadido (instalación mínima desatendida)."
  } else { Write-Warning "No encontré autounattend.xml junto al script." }
}

# payload de auto-instalación (MMS, dongle, OpenVPN) vía $OEM$
if ($Payload) {
  if (-not $Unattended) {
    Write-Warning "Con -Payload conviene -Unattended (SetupComplete.cmd se ejecuta igual, pero la instalación no será desatendida)."
  }
  # $OEM$ en \sources es copiado por Setup desde medio DVD.
  $oem   = Join-Path $iso "sources\`$OEM`$"
  $oemC  = Join-Path $oem "`$1\MMS_Setup"       # -> C:\MMS_Setup
  $oemWin= Join-Path $oem "`$`$\Setup\Scripts"  # -> C:\Windows\Setup\Scripts
  New-Item -ItemType Directory -Force -Path $oemC,$oemWin | Out-Null

  # SetupComplete.cmd (lo ejecuta Windows Setup al terminar, como SYSTEM)
  $sc = "$PSScriptRoot\scripts\SetupComplete.cmd"
  if (Test-Path $sc) { Copy-Item $sc (Join-Path $oemWin "SetupComplete.cmd") -Force }
  else { Write-Warning "Falta scripts\SetupComplete.cmd; la auto-instalación no se ejecutará." }

  # contenido de payload\ -> C:\MMS_Setup\ (MMS, dongle, openvpn, perfiles...)
  if (Test-Path $PayloadDir) {
    Copy-Item (Join-Path $PayloadDir "*") $oemC -Recurse -Force -ErrorAction SilentlyContinue
    $n = (Get-ChildItem $oemC -Recurse -File -ErrorAction SilentlyContinue | Measure-Object).Count
    Info "Payload inyectado en C:\MMS_Setup (ficheros: $n). Revisa que estén MMS/dongle/OpenVPN."
  } else { Write-Warning "No existe $PayloadDir" }
}

# repack bootable (BIOS + UEFI)
Info "Generando ISO final: $OutIso"
$bdata = "2#p0,e,b`"$iso\boot\etfsboot.com`"#pEF,e,b`"$iso\efi\microsoft\boot\efisys.bin`""
# oscdimg escribe su progreso por stderr: lo tratamos como texto (no como error)
# y comprobamos el codigo de salida real.
$ErrorActionPreference = "Continue"
& $oscdimg.FullName -m -o -u2 -udfver102 -bootdata:$bdata "$iso" "$OutIso" 2>&1 | ForEach-Object { "$_" }
$rc = $LASTEXITCODE
$ErrorActionPreference = "Stop"
if ($rc -ne 0) { throw "oscdimg devolvio codigo $rc" }
if (-not (Test-Path $OutIso)) { throw "oscdimg no genero la ISO $OutIso" }

Remove-Item $Work -Recurse -Force -ErrorAction SilentlyContinue
Info "LISTO: $OutIso  (súbela a Proxmox -> local -> ISO Images y úsala en create-vm.sh)"
