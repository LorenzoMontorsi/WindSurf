#!/bin/bash
# Downloads Wine (Sikarugir sources), applies the WindSurf patches,
# builds it and creates WindSurf.app + the installer .pkg in dist/.
#
# Requirements (MacPorts):
#   sudo port install x86_64-w64-mingw32-gcc pkgconfig bison freetype gnutls libsdl2
# plus MoltenVK (Homebrew: brew install molten-vk).
set -euo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"
WINE_REPO="https://github.com/Sikarugir-App/wine.git"
WINE_COMMIT="6a4bd25bb98dd0a840bef4a5ee8e8f4e07f3a987"   # Wine 11.23
SRC="$REPO/wine-src"
JOBS="$(sysctl -n hw.ncpu)"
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
mkdir -p "$SRC/build"; cd "$SRC/build"
[ -f Makefile ] || ../configure --prefix="$SRC/install" --enable-archs=x86_64 \
    CPPFLAGS="-I/opt/local/include -I/usr/local/opt/molten-vk/include" \
    LDFLAGS="-L/opt/local/lib -L/usr/local/opt/molten-vk/lib"

echo "==> Building ($JOBS cores, about an hour the first time)"
make -j"$JOBS"
make install

echo "==> Packaging"
WINE_SRC="$SRC" DIST="$REPO/dist" "$REPO/packaging/build-package.sh"
