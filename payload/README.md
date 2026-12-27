# payload/ — software para la auto-instalación

Deja aquí **tus** ficheros (software con licencia; **no** se suben a GitHub). El
script [`build-iso.ps1 -Payload`](../build-iso.ps1) los mete en la ISO dentro de
`$OEM$`, y Windows los copia a `C:\MMS_Setup` e instala solos al terminar la
instalación, mediante [`scripts/SetupComplete.cmd`](../scripts/SetupComplete.cmd).

```
payload/
├─ mms/        -> el MEET MANAGEMENT SOFTWARE de Fermax
│                 (idealmente con su srv_install.bat; o un setup*.exe / *.msi)
├─ dongle/     -> el driver del dongle USB (HASP/Sentinel): .exe o .msi
└─ openvpn/
   ├─ openvpn-*.msi   -> instalador de OpenVPN Community (descárgalo de openvpn.net)
   ├─ client/         -> perfil CLIENTE + certs (p. ej. CP-TORREBLANCA.ovpn, ca.crt...)
   └─ server/         -> config SERVIDOR + certs (server.ovpn, dh.pem, ta.key...)
```

## Notas

- **No incluyo** Windows, el MMS ni el driver del dongle (licencias): los pones tú.
- El **dongle** es USB físico: la ISO instala su *driver*, pero el dongle hay que
  **pasarlo por USB passthrough** a la VM (ver README principal).
- **OpenVPN (ambos)**: el instalador se instala en silencio y el **servicio queda en
  arranque MANUAL**. Copia tu perfil **cliente** en `client/` (para que la VM entre en
  la red de la placa por tu AC86U) y/o la config **servidor** en `server/`; luego, en
  la VM, activas el que necesites (`Servicios` → *OpenVPN*).
- Los **modificadores silenciosos** (`/S`, `/qn`…) dependen de cada instalador. Si
  alguno no se instala solo, míralo en `C:\MMS_Setup\setup.log` y ajusta
  `SetupComplete.cmd`.
- Si no usas `-Payload`, nada de esto se incluye: tendrás una ISO solo con VirtIO +
  instalación mínima.
