<p align="center"><img src="packaging/icon/icon-1024.png" width="140" alt="WindSurf 64-bit"> &nbsp; <img src="packaging/icon/icon-1024-blue.png" width="140" alt="WindSurf 32+64-bit"></p>

# WindSurf

WindSurf is a build of **Wine 11.23** for Intel Macs, made from the [Sikarugir](https://github.com/Sikarugir-App/wine) sources. It comes as a self-contained app and includes a patch that keeps Wine from freezing when Vulkan (MoltenVK) is broken.

## Two variants

| Variant | Icon | Runs | Size (pkg) |
|---|---|---|---|
| **32+64bit** | blue | 32-bit **and** 64-bit Windows programs (WoW64) | ~129 MB |
| **64bit** | red | 64-bit Windows programs only | ~56 MB |

Most older games and many installers are 32-bit, so pick **32+64bit** unless you are short on space. The 64-bit-only variant fails on 32-bit programs with `failed to load ...\syswow64\ntdll.dll`.

Both install as `/Applications/WindSurf.app` and share the same prefix, so installing one replaces the other.

The **32+64bit** variant also includes **GStreamer**, which Wine uses to play the videos in games (intro movies, cutscenes) through DirectShow, Media Foundation and Windows Media: MPEG-1/2, WMV/ASF, AVI, MP4, Matroska, Ogg, with the FFmpeg decoders. Without it, games such as GTA San Andreas crash at the intro movies (`unimplemented function winegstreamer.dll...`).

## The problem it solves

On some Macs, such as those with **Intel HD Graphics 4000 running OpenCore Legacy Patcher**, MoltenVK crashes (`abort`) while Wine lists the GPUs at startup. Wine catches the crash but never releases its display-device lock. From then on the whole prefix is stuck: `wineboot` never finishes, programs don't start, and the C: drive is left incomplete.

Every Wine distribution that ships MoltenVK is affected, including Wine Stable and Sikarugir/Kegworks.

## The patch

`patches/0001-win32u-fall-back-to-OpenGL-when-host-Vulkan-crashes.patch`

- It adds **`wine-vkprobe`**, a small helper that makes the same Vulkan calls Wine makes at startup: it creates an instance, lists the GPUs, and reads their properties and memory.
- Before loading the Vulkan library, `win32u` runs the helper in a **separate process**, with a 10-second time limit. If the helper crashes, hangs or returns an error, Wine turns Vulkan off and uses **OpenGL** instead of freezing.
- Set `WINE_VULKAN_PROBE=0` to skip the check.
- The check only runs on macOS.

When the fallback happens, the log shows:

```
err:vulkan:host_vulkan_works libMoltenVK.dylib crashes during initialization (signal 6),
disabling Vulkan (falling back to OpenGL)
```

## Installation

Download from the [latest release](https://github.com/LorenzoMontorsi/WindSurf/releases/latest):

- **`WindSurf-<version>-<variant>.pkg`**: the installer (recommended). Both are also in this repository: [`dist/WindSurf-11.23-32+64bit.pkg`](dist/WindSurf-11.23-32%2B64bit.pkg) and [`dist/WindSurf-11.23-64bit.pkg`](dist/WindSurf-11.23-64bit.pkg).
- **`WindSurf-<version>-<variant>-app.zip`**: the ready-made app. Unzip it and copy it anywhere. This option doesn't install the Terminal commands.

The package isn't signed by Apple. The first time, right-click it and choose **Open**, or go to System Settings → Privacy & Security → **Open Anyway**.

The package installs:
- `/Applications/WindSurf.app`. The app is self-contained: it bundles freetype, gnutls, SDL2, MoltenVK, GStreamer (32+64bit) and their dependencies, so you don't need MacPorts or Homebrew.
- The Terminal commands `windsurf-wine` and `windsurf-wineserver`.

## Usage

- Double-click the app to open an `.exe` or run `winecfg`.
- Drop an `.exe` or `.msi` onto the app icon, or use *Open With → WindSurf*.
- From the Terminal:
  ```
  windsurf-wine program.exe
  windsurf-wine winecfg
  windsurf-wineserver -k     # stops all Wine processes
  ```
- The prefix (the Windows "C: drive") lives in `~/.windsurf-wine`. Set `WINEPREFIX=...` to use a different one.

## Building from source

Requirements:

```
sudo port install x86_64-w64-mingw32-gcc i686-w64-mingw32-gcc pkgconfig bison freetype gnutls libsdl2
sudo port install gstreamer1 gstreamer1-gst-plugins-base gstreamer1-gst-plugins-good \
    gstreamer1-gst-plugins-bad gstreamer1-gst-plugins-ugly gstreamer1-gst-libav
brew install molten-vk
```

(`i686-w64-mingw32-gcc` and GStreamer are only needed for the 32+64bit variant.) Then run:

```
scripts/build.sh 32+64    # 32 and 64-bit programs (blue icon)
scripts/build.sh 64       # 64-bit programs only (red icon)
```

The script downloads the Wine sources at a pinned commit, applies the patches and compiles them. On a 4-core Intel Mac the 64bit build takes about an hour and the 32+64bit build about four. It then creates `dist/WindSurf.app`, `dist/WindSurf-<version>-<variant>.pkg` and the app zip.

## Repository layout

| Path | Contents |
|---|---|
| `patches/` | Patches to the Wine sources |
| `scripts/build.sh` | Download, patch, build and package |
| `packaging/` | Packaging script, library bundler, AppleScript launcher, icons |
| `dist/` | Prebuilt `.pkg` files (both variants), stored with [Git LFS](https://git-lfs.com): run `git lfs install` before cloning to get the real files |

## License

Wine and the changes in this repository are released under the **GNU LGPL 2.1 or later** (see `LICENSE`). The libraries bundled in the app keep their own licenses: FreeType (FTL/GPLv2), GnuTLS (LGPL), SDL2 (zlib), MoltenVK (Apache 2.0).
