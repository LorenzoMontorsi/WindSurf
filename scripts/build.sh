#!/bin/bash
# Downloads Wine (Sikarugir sources), applies the WindSurf patches,
# builds it and creates WindSurf.app + the installer .pkg in dist/.
#
# Usage: scripts/build.sh [64|32+64|32+64-fsr]
#   64         64-bit Windows programs only (default)
#   32+64      32 and 64-bit programs (WoW64); needs i686-w64-mingw32-gcc too
#   32+64-fsr  same build as 32+64, packaged as "WindSurf FSR.app" with FSR upscaling on
#
# Requirements (MacPorts):
#   sudo port install x86_64-w64-mingw32-gcc i686-w64-mingw32-gcc pkgconfig bison freetype gnutls libsdl2
# plus MoltenVK (Homebrew: brew install molten-vk).
set -euo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"
WINE_REPO="https://github.com/Sikarugir-App/wine.git"
WINE_COMMIT="6a4bd25bb98dd0a840bef4a5ee8e8f4e07f3a987"   # Wine 11.23
SRC="$REPO/wine-src"
JOBS="$(sysctl -n hw.ncpu)"
case "${1:-64}" in
    64)    ARCHS=x86_64;        VARIANT=64bit;    SUFFIX="" ;;
    32+64) ARCHS=i386,x86_64;   VARIANT=32+64bit; SUFFIX="-wow64" ;;
    32+64-fsr) ARCHS=i386,x86_64; VARIANT=32+64bit-FSR; SUFFIX="-wow64" ;;
    *) echo "usage: $0 [64|32+64|32+64-fsr]"; exit 1 ;;
esac
export PATH="/opt/local/bin:/opt/local/sbin:$PATH"

if [ ! -d "$SRC/.git" ]; then
    echo "==> Downloading Wine sources ($WINE_COMMIT)"
    git init -q "$SRC"
    git -C "$SRC" remote add origin "$WINE_REPO"
    git -C "$SRC" fetch -q --depth 1 origin "$WINE_COMMIT"
    git -C "$SRC" checkout -q FETCH_HEAD
    echo "==> Applying patches"
    for p in "$REPO"/patches/*.patch; do git -C "$SRC" apply "$p"; echo "   $(basename "$p")"; done
fi

echo "==> Configure"
mkdir -p "$SRC/build$SUFFIX"; cd "$SRC/build$SUFFIX"
# GStreamer (MacPorts) enables winegstreamer: videos in games (DirectShow, Media Foundation, WMV).
# Its dependencies would also switch on X11, Wayland, PulseAudio, dbus and Kerberos: keep them off.
[ -f Makefile ] || ../configure --prefix="$SRC/install$SUFFIX" --enable-archs="$ARCHS" \
    --without-x --without-wayland --without-dbus --without-pulse --without-krb5 --without-gssapi \
    CPPFLAGS="-I/opt/local/include -I/usr/local/opt/molten-vk/include" \
    LDFLAGS="-L/opt/local/lib -L/usr/local/opt/molten-vk/lib"

echo "==> Building ($JOBS cores, about an hour the first time)"
make -j"$JOBS"
make install

echo "==> Packaging"
WINE_SRC="$SRC" INSTALL="$SRC/install$SUFFIX" VARIANT="$VARIANT" DIST="$REPO/dist" \
    "$REPO/packaging/build-package.sh"
