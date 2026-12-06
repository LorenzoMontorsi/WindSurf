<p align="center"><img src="packaging/icon/icon-1024.png" width="160" alt="WindSurf"></p>

# WindSurf

Una build di **Wine 11.23** per Mac Intel (sorgenti [Sikarugir](https://github.com/Sikarugir-App/wine)), impacchettata come app autonoma, con una patch che evita il blocco di Wine quando Vulkan (MoltenVK) non funziona.

## Il problema che risolve

Su alcuni Mac, ad esempio quelli con **Intel HD Graphics 4000 e OpenCore Legacy Patcher**, MoltenVK va in crash (`abort`) mentre Wine elenca le GPU all'avvio. Wine intercetta il crash ma lascia bloccato il lock dei dispositivi video, e da quel momento tutto il prefisso resta fermo: `wineboot` non finisce, i programmi non partono, e il disco C: rimane incompleto.

Il problema riguarda tutte le distribuzioni che includono MoltenVK: Wine Stable, Sikarugir/Kegworks e altre.

## La patch

`patches/0001-win32u-fall-back-to-OpenGL-when-host-Vulkan-crashes.patch`

- Aggiunge **`wine-vkprobe`**, un piccolo programma che fa le stesse chiamate Vulkan che Wine fa all'avvio: crea l'istanza, elenca le GPU, legge proprietà e memoria.
- Prima di caricare la libreria Vulkan, `win32u` lo esegue in un **processo separato** con un limite di 10 secondi. Se va in crash, si blocca o restituisce un errore, Vulkan viene disattivato e Wine usa **OpenGL** invece di bloccarsi.
- `WINE_VULKAN_PROBE=0` salta il controllo.
- È attiva solo su macOS.

Nel log si vede così:

```
err:vulkan:host_vulkan_works libMoltenVK.dylib crashes during initialization (signal 6),
disabling Vulkan (falling back to OpenGL)
```

## Installazione

Scarica dalla [release più recente](https://github.com/LorenzoMontorsi/WindSurf/releases/latest):

- **`WindSurf-<versione>.pkg`**: l'installatore, consigliato (si trova anche nel repository: [`dist/WindSurf-11.23.pkg`](dist/WindSurf-11.23.pkg));
- **`WindSurf-<versione>-app.zip`**: l'app pronta, da estrarre e copiare dove vuoi (senza i comandi da Terminale).

Il pacchetto non è firmato: al primo avvio usa clic destro → **Apri**, oppure Impostazioni di Sistema → Privacy e sicurezza → **Apri comunque**.

Il pacchetto installa:
- `/Applications/WindSurf.app`, autonoma: include freetype, gnutls, SDL2, MoltenVK e le loro dipendenze, quindi non servono MacPorts né Homebrew;
- i comandi da Terminale `windsurf-wine` e `windsurf-wineserver`.

## Uso

- Doppio clic sull'app: puoi aprire un `.exe` o lanciare `winecfg`.
- Trascina un `.exe` o un `.msi` sull'icona, oppure usa *Apri con → WindSurf*.
- Da Terminale:
  ```
  windsurf-wine programma.exe
  windsurf-wine winecfg
  windsurf-wineserver -k     # chiude tutti i processi Wine
  ```
- Il prefisso (il "disco C:") è `~/.windsurf-wine`. Puoi cambiarlo con `WINEPREFIX=...`.

## Compilare da sorgente

Requisiti:

```
sudo port install x86_64-w64-mingw32-gcc pkgconfig bison freetype gnutls libsdl2
brew install molten-vk
```

Poi:

```
scripts/build.sh
```

Lo script scarica i sorgenti Wine al commit fissato, applica le patch, compila (la prima volta circa un'ora con 4 core) e crea `dist/WindSurf.app` e `dist/WindSurf-<versione>.pkg`.

## Struttura

| Percorso | Contenuto |
|---|---|
| `patches/` | Patch ai sorgenti di Wine |
| `scripts/build.sh` | Download, patch, compilazione e pacchetto |
| `packaging/` | Script di impacchettamento, launcher AppleScript, icona |
| `dist/` | Pacchetto `.pkg` già pronto |

## Licenza

Wine e le modifiche di questo repository sono distribuiti sotto **GNU LGPL 2.1 o successiva** (vedi `LICENSE`). Le librerie incluse nell'app mantengono le rispettive licenze: FreeType (FTL/GPLv2), GnuTLS (LGPL), SDL2 (zlib), MoltenVK (Apache 2.0).
