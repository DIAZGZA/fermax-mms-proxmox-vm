#!/usr/bin/env bash
# Crea una VM mínima en Proxmox para el Software de Gestión MEET (MMS, Ref. 9540).
# Ejecútalo EN EL HOST PROXMOX (como root). Revisa las variables antes de lanzarlo.
#
#   bash create-vm.sh
#
# Después: arranca la VM, instala Windows, instala el MMS y pasa el dongle USB
# (ver README). El MMS es una app de 32 bits; con Windows 10 x86 o Windows 7 x86
# y pocos recursos funciona de sobra.
set -euo pipefail

# ---------------- Variables (AJÚSTALAS) ----------------
VMID=9540                       # id libre de VM en Proxmox
NAME="fermax-mms"
MEM=3072                        # RAM en MB (mínimo cómodo: 2048-4096)
CORES=2                         # vCPU (mínimo: 2)
DISK=60                         # disco en GB (el MMS + MySQL caben en ~20; 60 sobra)
STORAGE="local-lvm"            # almacenamiento de Proxmox para el disco
BRIDGE="vmbr0"                 # puente de red
ISO_STORAGE="local"            # almacenamiento donde está la ISO
ISO="Win10_x86.iso"            # nombre de la ISO de Windows (x86 / 32 bits)
OSTYPE="win10"                 # win10 o win7
# -------------------------------------------------------

echo ">> Creando VM $VMID ($NAME): ${CORES} vCPU, ${MEM}MB RAM, ${DISK}GB disco"

# NIC = e1000 (driver integrado en Windows). La ISO lleva VirtIO solo en boot.wim
# (el instalador ve el disco virtio-scsi y el SO arranca), pero NO en la imagen del
# SO, asi que la RED virtio no tendria driver. Con e1000 la red va de fabrica.
# Si prefieres NIC virtio, instala NetKVM dentro de la VM y cambia a: --net0 virtio,...
qm create "$VMID" \
  --name "$NAME" \
  --memory "$MEM" \
  --cores "$CORES" \
  --cpu host \
  --ostype "$OSTYPE" \
  --machine q35 \
  --scsihw virtio-scsi-single \
  --scsi0 "${STORAGE}:${DISK}" \
  --net0 e1000,bridge="$BRIDGE" \
  --ide2 "${ISO_STORAGE}:iso/${ISO},media=cdrom" \
  --boot "order=ide2;scsi0" \
  --vga std \
  --agent 1

cat <<EON

>> VM $VMID creada.

DRIVERS VirtIO (2º CD) — recomendado para el disco virtio-scsi:
  Descarga virtio-win.iso:
    https://fedorapeople.org/groups/virt/virtio-win/direct-downloads/archive-virtio/virtio-win-0.1.302-1/virtio-win-0.1.302.iso
  (o en Proxmox: local -> ISO Images -> Download from URL). Luego:
    qm set $VMID -ide3 ${ISO_STORAGE}:iso/virtio-win.iso,media=cdrom
  En la instalacion: Cargar controlador -> vioscsi\\w10\\x86 (y NetKVM\\w10\\x86 para red).

SIGUIENTE (dongle USB, en el HOST Proxmox):
  1) Enchufa el dongle USB de Fermax en el servidor Proxmox.
  2) Localízalo:   lsusb
     Busca la línea del dongle (p. ej. SafeNet/Aladdin HASP, Feitian...).
     Apunta su id  VENDOR:PRODUCT  (p. ej. 0529:0001).
  3) Pásalo a la VM:
       qm set $VMID -usb0 host=VENDOR:PRODUCT
     (o por puerto físico:  qm set $VMID -usb0 host=BUS-PORT )
  4) Arranca:   qm start $VMID   y entra por consola/noVNC.

Luego instala Windows (x86), instala el driver del dongle y el MMS. Ver README.
EON
