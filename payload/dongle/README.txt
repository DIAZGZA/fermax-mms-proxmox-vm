Deja aqui el driver del dongle (Sentinel/HASP Run-time).

Descargalo del portal OFICIAL de Thales (exige aceptar la licencia):
  https://cpl.thalesgroup.com/software-monetization/sentinel-drivers
Fichero: Sentinel_LDK_Run-time_setup.zip  (~51 MB, v10.41; MD5 9cc544b73e2a266fa28783532149014c)
Deja el .zip en esta carpeta: SetupComplete.cmd lo descomprime y ejecuta HASPUserSetup.exe /S.

El dongle es USB fisico: pasalo por USB passthrough a la VM:
  qm set <VMID> -usb0 host=VENDOR:PRODUCT
