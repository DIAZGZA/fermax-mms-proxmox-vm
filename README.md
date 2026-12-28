# Fermax MMS en una VM de Proxmox (recursos mínimos)

Guía y scripts para ejecutar el **Software de Gestión MEET** de Fermax
(**MMS**, Ref. 9540) en una **máquina virtual Windows mínima** sobre **Proxmox**,
con el **dongle USB** pasado por *passthrough*, e integrarlo con **Home Assistant**.

> ¿Por qué una VM y no un add-on? El MMS es una aplicación **Windows** (con MySQL y
> Tomcat embebidos) y **necesita su dongle USB** (llave HASP con driver de Windows).
> No se puede ejecutar en un contenedor Linux de Home Assistant. La vía correcta es
> una **VM Windows** en el mismo Proxmox que ya aloja tu HAOS.

## Qué aporta el MMS

- **Central de conserjería** y gestión de la instalación MEET.
- Alta y gestión de **dispositivos** (monitores, placas, conserjería, grupos).
- **Control de accesos**: tarjetas **RFID** y **reconocimiento facial**.
- **Alarmas**, mensajes, registros de **llamadas** y de **accesos**, estado **online**
  y **registro SIP** de los dispositivos.
- Base de datos **MySQL `fermax`** con toda la configuración, y **webhooks** de
  eventos (apertura/tarjeta/llamada/cara/alarma).

> El MMS **no** transporta audio/vídeo. Para ver/oír/abrir por SIP usa el add-on
> [Fermax MEET SIP](https://github.com/DIAZGZA/ha_addon_fermax_meet_sip); para el
> aviso de timbre + foto en local, [Fermax MEET Local](https://github.com/DIAZGZA/ha_addon_fermax_meet_local).

## Recursos mínimos de la VM

| Recurso | Mínimo | Recomendado |
|---------|--------|-------------|
| vCPU | 2 | 2 |
| RAM | 2 GB | 3–4 GB |
| Disco | 20 GB | 60 GB |
| SO | Windows 7 **x86** | Windows 10 **x86** (32 bits) |
| USB | 1 puerto (para el dongle) | — |

El MMS es una aplicación de **32 bits**: usa una ISO de Windows **x86**. Con esto
sobra; es un software ligero (el manual pedía Windows 7 32-bit, Dual-Core 2,5 GHz).

## ¿De dónde saco la ISO de Windows?

Necesitas Windows en **x86 (32 bits)** porque el MMS es una app de 32 bits.

- **Windows 10 x86 (recomendado)** — es el **último** Windows con versión de 32 bits.
  Descárgalo oficialmente de Microsoft:
  <https://www.microsoft.com/es-es/software-download/windows10> → *Descargar ahora
  la herramienta* (Media Creation Tool) → **Arquitectura: 32 bits (x86)** → genera la
  ISO. Puedes instalarlo **sin activar** para probar, o activarlo con tu licencia.
- **Windows 7 x86** — Microsoft ya **no lo distribuye** (fin de soporte 2020); solo
  si conservas tu medio/licencia. No recomendado.

**Subir la ISO a Proxmox**: *Datacenter → nodo → `local` → ISO Images → Upload*
(o cópiala a `/var/lib/vz/template/iso/`). Usa ese nombre en `ISO=` de `create-vm.sh`.

### Drivers VirtIO (método de 2 CD, recomendado)

`create-vm.sh` usa disco **virtio-scsi** y red **virtio** (rápidos), que piden los
drivers **VirtIO** durante la instalación. La forma más sencilla es montar la ISO
`virtio-win` como **2º CD** y cargar el driver al elegir disco. No necesitas ADK ni
generar una ISO personalizada.

**Descargar `virtio-win.iso`** (ISO libre de Red Hat):

```
https://fedorapeople.org/groups/virt/virtio-win/direct-downloads/archive-virtio/virtio-win-0.1.302-1/virtio-win-0.1.302.iso
```

> Usa esa **URL directa** (versionada, en `https`). La ruta cómoda
> `.../stable-virtio/virtio-win.iso` **redirige (301) a `http://`** y el descargador
> de Proxmox puede fallar; por eso aquí va el enlace final directo (0.1.302, ~836 MB).

**Truco**: en Proxmox bájala directa al host en *Datacenter → nodo → `local` → ISO
Images → **Download from URL*** (pega la URL → *Query URL* → *Download*).

**Añadir el 2º CD a la VM** (tras `create-vm.sh`):

```bash
qm set <VMID> -ide3 local:iso/virtio-win.iso,media=cdrom
```

**Durante la instalación de Windows**, en «¿Dónde instalar?» no verás el disco
(es virtio-scsi):

1. **Cargar controlador → Examinar** → CD de virtio-win → `vioscsi\w10\x86` → Aceptar.
2. (Opcional) carga también `NetKVM\w10\x86` para la red.
3. Selecciona el disco y continúa. Ya en Windows, instala el resto con
   `virtio-win-gt-x86.msi`. Después puedes quitar los dos CD.

> **Alternativa sin drivers**: en `create-vm.sh` cambia `--scsi0` por `--sata0` y
> `--net0 virtio,...` por `--net0 e1000,...` (algo más lento, pero instala directo
> sin cargar ningún driver).

## (Opcional) ISO con VirtIO dentro + instalación mínima

Si prefieres **no** depender de un 2º CD de drivers y que la instalación sea
**mínima y desatendida**, genera una ISO personalizada con
[`build-iso.ps1`](build-iso.ps1): inyecta los drivers **VirtIO** dentro de tu ISO
de Windows 10 x86 y (opcional) añade [`autounattend.xml`](autounattend.xml).

**En este PC Windows, como Administrador:**

```powershell
.\build-iso.ps1 -SourceIso C:\isos\Win10_x86.iso `
                -VirtioIso C:\isos\virtio-win.iso `
                -OutIso    C:\isos\Win10_x86_MMS.iso `
                -Unattended
```

Requisitos: **DISM** (incluido en Windows) y **oscdimg.exe** del
[Windows ADK](https://learn.microsoft.com/windows-hardware/get-started/adk-install)
(«Deployment Tools»). El script monta tu ISO, inyecta en `boot.wim` (para que el
instalador vea el disco virtio-scsi) y en `install.wim` todos los drivers VirtIO
**w10\x86**, copia el `autounattend.xml` si usas `-Unattended`, y reempaqueta una ISO
arrancable (BIOS + UEFI).

Ajusta en [`autounattend.xml`](autounattend.xml) la **edición** (`/IMAGE/NAME`), la
**zona horaria**, el **usuario** y, sobre todo, la **contraseña** de ejemplo. Con la
ISO ya con drivers, en `create-vm.sh` puedes dejar el disco **virtio-scsi** sin tocar
nada.

> No puedo descargar Windows por ti (licencia/EULA de Microsoft): el script parte de
> **tu** ISO oficial x86 y de la ISO libre `virtio-win`.

### ISO «todo en uno» (VirtIO + MMS + dongle + OpenVPN, autoinstalable)

Puedes ir un paso más allá y que la ISO, además de los drivers VirtIO y la
instalación mínima, **instale sola** el MMS, el driver del dongle y OpenVPN
(cliente **y** servidor). Deja tus ficheros en la carpeta
[`payload/`](payload/README.md) y añade `-Payload`:

```powershell
.\build-iso.ps1 -SourceIso C:\isos\Win10_x86.iso `
                -VirtioIso C:\isos\virtio-win.iso `
                -OutIso    C:\isos\Win10_x86_MMS.iso `
                -Unattended -Payload
```

El script mete tu `payload/` en la ISO (`$OEM$` → `C:\MMS_Setup`) y Windows, al
terminar de instalarse, ejecuta [`scripts/SetupComplete.cmd`](scripts/SetupComplete.cmd)
que instala en silencio: **exclusión de Windows Defender → Visual C++ Redistributables
x86 (2008/2010/2015) → driver del dongle → OpenVPN (servicio en manual, con tus
perfiles cliente/servidor) → MMS** (`srv_install.bat` o `setup.exe`).

> **VC++ y antivirus**: el MMS/watchdog pide los **VC++ 2008/2010/2015 (x86)** o da
> error de DLL faltante; el script los instala. Además añade una **exclusión de
> Defender** para `C:\MMS_Setup` y `C:\meet`, porque el antivirus puede borrar el
> ejecutable del MMS.

> **Varios despliegues MMS**: si pones varias carpetas en `payload/mms/` (p. ej.
> `CP_Torreblanca` y `Torreblanca50`), se **autoinstala una** (la primera) y las demás
> quedan en `C:\MMS_Setup\mms\` para que **introduzcas cada servidor** después desde
> el propio MMS.

Qué poner en `payload/` (software con licencia; **no** se sube a GitHub):

| Carpeta | Contenido |
|---------|-----------|
| `payload/mms/` | El MEET MANAGEMENT SOFTWARE (idealmente con `srv_install.bat`). |
| `payload/dongle/` | El driver del dongle USB (HASP/Sentinel): `.exe` o `.msi`. |
| `payload/openvpn/` | `openvpn-*.msi` + perfiles en `client/` y config en `server/`. |
| `payload/vcredist/` | VC++ x86: `vc2008_x86.exe`, `vc2010_x86.exe`, `vc2015_x86.exe`. |

> Recuerda: el **dongle** es USB físico → pásalo por **USB passthrough** a la VM
> (`qm set <VMID> -usb0 host=VENDOR:PRODUCT`). Y revisa `C:\MMS_Setup\setup.log` en la
> VM si algún instalador necesita otros modificadores silenciosos.

## 1) Crear la VM

En el **host Proxmox** (como root), ajusta las variables de [`create-vm.sh`](create-vm.sh)
(ID, ISO, almacenamiento, puente) y ejecútalo:

```bash
bash create-vm.sh
```

## 2) Pasar el dongle USB a la VM

En el host Proxmox, con el dongle enchufado:

```bash
lsusb                       # localiza el dongle -> VENDOR:PRODUCT (p. ej. 0529:0001)
qm set <VMID> -usb0 host=VENDOR:PRODUCT
```

También puedes anclarlo a un **puerto físico** (`host=BUS-PORT`) para que no dependa
del id. Arranca la VM: `qm start <VMID>`.

## 3) Instalar Windows y el MMS

1. Instala Windows (x86) por la consola noVNC de Proxmox.
2. Instala el **driver del dongle** (HASP/Sentinel) y comprueba que Windows lo ve.
3. Copia la carpeta del **MEET MANAGEMENT SOFTWARE**, ejecuta `srv_install.bat`,
   reinicia, y abre `watchdog.exe` + `MEET MANAGEMENT SOFTWARE.exe`.
4. Entra con el instalador (por defecto `installer` / `123456`, **cámbiala**).
5. Pon la **IP del PC/VM** igual que la indicada en "IP DEL SOFTWARE" de cada
   dispositivo MEET (la VM debe estar en la red de la instalación; si está en otra
   red/ISP, usa **VPN**).

## 4) Integrar con Home Assistant

La VM del MMS y Home Assistant conviven en el mismo Proxmox. Formas de integrar:

- **Base de datos** `fermax` (MySQL en `127.0.0.1:4406`, usuario `root`): HA puede
  leer dispositivos, IPs, usuarios, tarjetas RFID, desvíos, registros de llamadas y
  de accesos (sensor SQL o un pequeño puente).
- **Webhooks del MMS** (`bin/msg.xml`, sección `redirect`): el MMS puede hacer POST
  a una URL (apertura/tarjeta/llamada/cara/alarma) a un endpoint en HA.
- **Eventos de la placa**: en paralelo, el add-on
  [Fermax MEET Local](https://github.com/DIAZGZA/ha_addon_fermax_meet_local) recibe
  la pulsación del botón y la foto directamente de la placa (puerto 9800).

> Seguridad: el MMS trae MySQL con `root` sin contraseña y `--skip-grant`. Déjalo
> accesible **solo** en la red local/VPN y, si expones algo a HA, hazlo con cuidado.

---

### Notas

- Esto es una **guía de despliegue** (no distribuye el MMS ni Windows: usa tu
  licencia/dongle y tu ISO de Windows).
- Traducciones (EN/FR/IT/DE/PT) pendientes.
