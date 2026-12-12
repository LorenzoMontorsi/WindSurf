<p align="center"><img src="packaging/icon/icon-1024.png" width="140" alt="WindSurf 64-bit"> &nbsp; <img src="packaging/icon/icon-1024-blue.png" width="140" alt="WindSurf 32+64-bit"> &nbsp; <img src="packaging/icon/icon-1024-green.png" width="140" alt="WindSurf FSR"></p>

# WindSurf

WindSurf is a build of **Wine 11.23** for Intel Macs, made from the [Sikarugir](https://github.com/Sikarugir-App/wine) sources. It comes as a self-contained app and includes a patch that keeps Wine from freezing when Vulkan (MoltenVK) is broken.

## Three variants

| Variant | Icon | Runs | Size (pkg) |
|---|---|---|---|
| **32+64bit** | blue | 32-bit **and** 64-bit Windows programs (WoW64) | ~129 MB |
| **32+64bit-FSR** | green | Same as blue, with **FSR upscaling** on (see below). Installs as `WindSurf FSR.app` | ~129 MB |
| **64bit** | red | 64-bit Windows programs only | ~56 MB |

Most older games and many installers are 32-bit, so pick **32+64bit** unless you are short on space. The 64-bit-only variant fails on 32-bit programs with `failed to load ...\syswow64\ntdll.dll`.

Blue and red both install as `/Applications/WindSurf.app`, so installing one replaces the other. Green installs as `/Applications/WindSurf FSR.app` next to them. All three share the same prefix.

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

## Direct3D 10/11 on the OpenGL fallback

`patches/0002-wined3d-allow-D3D10-feature-levels-on-macOS-OpenGL.patch`

macOS stops at OpenGL 4.1. Stock wined3d needs two newer extensions before it reports any Direct3D 10 feature level:

- `GL_EXT_shader_integer_mix` (GL 4.5), for shader model 4;
- `GL_ARB_polygon_offset_clamp` (GL 4.6), for feature level 10_0 and above.

Without them, every Mac reports feature level **9_3**. Direct3D 11 games then fall back to Direct3D 9 or crash. One example is RIDE (2015): `RideX64.exe` falls back to D3D9, but its post-processing (YEBIS) is D3D11-only, so it crashes on a NULL device context.

The patch:
- Writes the float→int/uint conversions (`ftoi`/`ftou`, the only users of integer `mix()`) with GLSL 1.50 arithmetic when the extension is missing. The result is the same: clamped to the range, NaN becomes 0.
- Removes the `polygon_offset_clamp` requirement. Without the extension, wined3d already ignores only the depth bias clamp.

The result is feature level **10_1** on an Intel HD 4000 under OCLP. Feature level 11 still needs compute shaders and UAVs, which GL 4.1 doesn't have.

## Videos that hang instead of failing

`patches/0003-winegstreamer-fail-instead-of-hanging-when-an-element-is-missing.patch`

For every decoded video stream winegstreamer builds a GStreamer chain: `videoconvert`, `deinterlace`, `videoflip`, `videoconvert`. If one of these elements is missing, the stream is never linked, and `wg_parser_connect()` waits forever for its first buffer. The game then freezes on a black screen; RIDE did this on its first video. The patch reports an error instead, so the program can skip the video.

The packaging also bundles the `videofilter` plugin (gst-plugins-good), which contains `videoflip`. Earlier builds left it out.

## Depth-only draws on macOS

`patches/0004-wined3d-attach-an-empty-fragment-shader-to-D3D10-draws-without-pixel-shader.patch`

In Direct3D 10/11 a draw may have no pixel shader, for example for shadow maps or a depth pre-pass. wined3d then links a GL program that has only a vertex shader. The GL spec allows this, but the macOS driver rejects every such draw with `GL_INVALID_OPERATION` ("Program does not contain fragment shader"). In RIDE that was tens of thousands of draws a minute and a black screen. The patch attaches an empty fragment shader to these programs; it writes nothing, just like the missing pixel shader.

## Sprites drawn with D3DXSPRITE_BILLBOARD

`patches/0006-d3dx9-implement-billboard-and-object-space-sprites.patch`

SBK Generations shows its intro videos and menus through D3DX9 sprites with the `D3DXSPRITE_BILLBOARD` flag. It also sets a sprite transform that maps pixels to clip space, and its own render states, including clockwise culling. Wine's D3DX9 had `SetWorldViewLH/RH` as stubs and ignored the flag, so it still applied its screen-space projection and every frame collapsed into a single pixel. Its sprites were also made of clockwise triangles, which the game culls. The result was a black screen with the music playing. The patch implements `SetWorldViewLH/RH`, `D3DXSPRITE_BILLBOARD` and `D3DXSPRITE_OBJECTSPACE`, and draws the sprites counter-clockwise as the game expects.

## FSR upscaling (green variant)

`patches/0005-win32u-add-FSR-1.0-upscaling-for-emulated-fullscreen-modes.patch`

On a weak GPU, running a game below the screen resolution is the easiest way to gain frame rate, but the stretched image is blurry. With `WINE_FULLSCREEN_FSR=1`, Wine emulates full-screen display modes. The game renders at the resolution you pick, and Wine upscales each frame to the screen with **AMD FidelityFX Super Resolution 1.0** (EASU edge-adaptive upscaling + RCAS sharpening) instead of a bilinear stretch. This is the same idea as the "fullscreen FSR" of Proton on the Steam Deck. It works with any Direct3D 9/10/11 or OpenGL game, and it only needs OpenGL 3.3 pixel shaders, so it runs on an HD 4000.

- The green app has it on. In the game, pick a full-screen resolution lower than the screen, for example 1024×640 on a 1280×800 screen.
- `WINE_FULLSCREEN_FSR_STRENGTH=0`…`5` sets the sharpening: 0 is the sharpest, the default is 2.
- `WINE_FULLSCREEN_FSR=0` turns it off. In the blue and red apps it is off, and `WINE_FULLSCREEN_FSR=1 windsurf-wine game.exe` turns it on.

This is not OptiScaler: OptiScaler replaces DLSS/FSR 2/XeSS in games that already support them, and those need compute shaders that OpenGL 4.1 on macOS doesn't have. FSR 1.0 works on the finished frame, so any game benefits.

## Installation

Download from the [latest release](https://github.com/LorenzoMontorsi/WindSurf/releases/latest):

- **`WindSurf-<version>-<variant>.pkg`**: the installer (recommended). Both are also in this repository: [`dist/WindSurf-11.23-32+64bit.pkg`](dist/WindSurf-11.23-32%2B64bit.pkg) and [`dist/WindSurf-11.23-64bit.pkg`](dist/WindSurf-11.23-64bit.pkg), and the green one [`dist/WindSurf-11.23-32+64bit-FSR.pkg`](dist/WindSurf-11.23-32%2B64bit-FSR.pkg).
- **`WindSurf-<version>-<variant>-app.zip`**: the ready-made app. Unzip it and copy it anywhere. This option doesn't install the Terminal commands.

The package isn't signed by Apple. The first time, right-click it and choose **Open**, or go to System Settings → Privacy & Security → **Open Anyway**.

The package installs:
- `/Applications/WindSurf.app`. The app is self-contained: it bundles freetype, gnutls, SDL2, MoltenVK, GStreamer (32+64bit) and their dependencies, so you don't need MacPorts or Homebrew.
- The Terminal commands `windsurf-wine` and `windsurf-wineserver` (green: `windsurf-wine-fsr` and `windsurf-wineserver-fsr`).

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
scripts/build.sh 32+64-fsr  # green FSR app (reuses the 32+64 build)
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
