#!/bin/bash
# Builds a self-contained "WindSurf.app" and the installer .pkg in dist/.
# Usage: packaging/build-package.sh   (after "make install")
# Environment:
#   INSTALL  Wine install prefix (default: <wine source>/install)
#   VARIANT  name suffix: "64bit" (64-bit programs only), "32+64bit" (WoW64: 32 and 64-bit programs)
#            or "32+64bit-FSR" (WoW64 with FSR upscaling on by default: "WindSurf FSR.app", green icon,
#            installed next to WindSurf.app)
set -euo pipefail
PKG_DIR="$(cd "$(dirname "$0")" && pwd)"
# Wine source tree (with build/ and install/): defaults to the folder above packaging/
ROOT="${WINE_SRC:-$(cd "$PKG_DIR/.." && pwd)}"
DIST="${DIST:-$ROOT/dist}"
INSTALL="${INSTALL:-$ROOT/install}"
VARIANT="${VARIANT:-64bit}"
VERSION="$(sed 's/Wine version //' "$ROOT/VERSION")"
FSR=0; NAME=WindSurf; ID=windsurf; SUFFIX=""
case "$VARIANT" in *-FSR) FSR=1; NAME="WindSurf FSR"; ID=windsurf-fsr; SUFFIX=-fsr ;; esac
APP="$DIST/$NAME.app"
RES="$APP/Contents/Resources"
EXT_LIBS=(/opt/local/lib/libfreetype.6.dylib /opt/local/lib/libgnutls.30.dylib
          /opt/local/lib/libSDL2-2.0.0.dylib /usr/local/opt/molten-vk/lib/libMoltenVK.dylib)
# GStreamer plugins bundled when Wine was built with winegstreamer (game videos: MPEG, WMV/ASF, AVI, MP4, Ogg...)
GST_PREFIX=/opt/local
GST_PLUGINS=(coreelements playback typefindfunctions app pbtypes videoconvertscale videorate deinterlace videofilter
             audioconvert audioresample audiorate volume rawparse audioparsers videoparsersbad
             mpegpsdemux mpegtsdemux asf avi isomp4 matroska ogg wavparse id3demux apetag
             vorbis theora opus flac mpg123 libav)
STRIP_PE=/opt/local/bin/x86_64-w64-mingw32-strip
STRIP_PE32=/opt/local/bin/i686-w64-mingw32-strip

echo "==> Wine $VERSION ($VARIANT)"
rm -rf "$APP" "$DIST/WindSurf-$VERSION-$VARIANT.pkg"; mkdir -p "$DIST"

echo "==> App (AppleScript)"
osacompile -o "$APP" "$PKG_DIR/launcher.applescript"
PL="$APP/Contents/Info.plist"
plutil -replace CFBundleIdentifier -string "local.$ID.app" "$PL"
plutil -replace CFBundleName -string "$NAME" "$PL"
plutil -replace CFBundleShortVersionString -string "$VERSION" "$PL"
plutil -replace CFBundleDocumentTypes -json '[{"CFBundleTypeName":"Windows program","CFBundleTypeRole":"Viewer","LSHandlerRank":"Alternate","CFBundleTypeIconFile":"WindSurf","LSItemContentTypes":["com.microsoft.windows-executable","com.microsoft.windows-dynamic-link-library","com.microsoft.msi-installer"],"CFBundleTypeExtensions":["exe","msi","bat"]}]' "$PL"
# red icon: 64-bit only build; blue icon: 32+64-bit build; green icon: 32+64-bit build with FSR
ICON="$PKG_DIR/icon/WindSurf.icns"
[ "$VARIANT" = "32+64bit" ] && ICON="$PKG_DIR/icon/WindSurf-blue.icns"
[ "$FSR" = 1 ] && ICON="$PKG_DIR/icon/WindSurf-green.icns"
# The launcher is a droplet (it accepts dropped files): osacompile names its icon
# "droplet" and also puts the default droplet icon in Assets.car, which macOS
# prefers to any .icns. Use our own icon file only.
rm -f "$RES/applet.icns" "$RES/droplet.icns" "$RES/Assets.car"
cp "$ICON" "$RES/WindSurf.icns"
plutil -replace CFBundleIconFile -string WindSurf "$PL"
plutil -remove CFBundleIconName "$PL" 2>/dev/null || true

echo "==> Copying Wine (without headers, import libraries and man pages: only needed to build Winelib programs)"
mkdir -p "$RES/wine"
rsync -a --exclude include --exclude share/man --exclude 'lib/wine/*/*.a' "$INSTALL/" "$RES/wine/"

echo "==> Stripping debug symbols"
PE_FILES=(-type f \( -name '*.dll' -o -name '*.exe' -o -name '*.sys' -o -name '*.drv' -o -name '*.cpl' -o -name '*.ocx' -o -name '*.acm' -o -name '*.ax' -o -name '*.ds' -o -name '*.tlb' -o -name '*.msstyles' \))
find "$RES/wine/lib/wine/x86_64-windows" "${PE_FILES[@]}" -exec "$STRIP_PE" --strip-debug {} + 2>/dev/null || true
if [ -d "$RES/wine/lib/wine/i386-windows" ]; then
    find "$RES/wine/lib/wine/i386-windows" "${PE_FILES[@]}" -exec "$STRIP_PE32" --strip-debug {} + 2>/dev/null || true
fi
find "$RES/wine/lib/wine/x86_64-unix" "$RES/wine/bin" -type f -perm +111 -exec sh -c 'file "$1" | grep -q Mach-O && strip -S "$1"' _ {} \; 2>/dev/null || true
find "$RES/wine/lib/wine/x86_64-unix" -name '*.so' -exec strip -S {} \; 2>/dev/null || true

echo "==> Bundling external libraries (MacPorts / MoltenVK / GStreamer)"
LIBDIR="$RES/wine/lib/external"
FIX=()
# winegstreamer (video/audio decoding for DirectShow, Media Foundation, WMV): only in builds with GStreamer
GST_SO="$RES/wine/lib/wine/x86_64-unix/winegstreamer.so"
PLUGINS=()
if [ -f "$GST_SO" ]; then
    FIX+=("$GST_SO")
    mkdir -p "$RES/wine/libexec"
    cp "$GST_PREFIX/libexec/gstreamer-1.0/gst-plugin-scanner" "$RES/wine/libexec/"
    FIX+=("$RES/wine/libexec/gst-plugin-scanner")
    for p in "${GST_PLUGINS[@]}"; do
        f="$GST_PREFIX/lib/gstreamer-1.0/libgst$p.dylib"
        [ -f "$f" ] && PLUGINS+=("$f") || echo "   warning: GStreamer plugin '$p' not installed"
    done
fi
python3 -I "$PKG_DIR/bundle-libs.py" "$LIBDIR" --libs "${EXT_LIBS[@]}" \
    ${PLUGINS[@]+--plugins "$RES/wine/lib/gstreamer-1.0" "${PLUGINS[@]}"} ${FIX[@]+--fix "${FIX[@]}"}

echo "==> Launcher script"
cat > "$RES/windsurf-wine" <<'SH'
#!/bin/bash
# WindSurf: runs the Wine bundled in the app.
# Terminal usage: windsurf-wine program.exe | windsurf-wine winecfg | ...
# Default prefix: ~/.windsurf-wine (change it with WINEPREFIX=...)
# Wine tests Vulkan first (wine-vkprobe); if it hangs or crashes, Wine uses OpenGL.
SELF="$0"; while [ -L "$SELF" ]; do SELF="$(readlink "$SELF")"; done
RES="$(cd "$(dirname "$SELF")" && pwd)"
export DYLD_FALLBACK_LIBRARY_PATH="$RES/wine/lib/external:/usr/lib"
export WINEPREFIX="${WINEPREFIX:-$HOME/.windsurf-wine}"
export WINEDEBUG="${WINEDEBUG:--all}"
# GStreamer bundled in the app (videos in games): never load plugins from MacPorts/Homebrew
if [ -d "$RES/wine/lib/gstreamer-1.0" ]; then
    export GST_PLUGIN_SYSTEM_PATH_1_0="$RES/wine/lib/gstreamer-1.0" GST_PLUGIN_PATH_1_0=""
    export GST_PLUGIN_SCANNER_1_0="$RES/wine/libexec/gst-plugin-scanner"
    export GST_REGISTRY_1_0="$HOME/Library/Caches/WindSurf/gstreamer-registry.bin"
fi
@FSR@
case "$(basename "$0")" in
    windsurf-wineserver*) exec "$RES/wine/bin/wineserver" "$@" ;;
    *) exec "$RES/wine/bin/wine" "$@" ;;
esac
SH
FSR_ENV=""
if [ "$FSR" = 1 ]; then
    FSR_ENV='# FSR 1.0 upscaling: games in full screen at a resolution lower than the screen are upscaled
# with AMD FidelityFX Super Resolution instead of being stretched. Pick a lower resolution in the game.
# WINE_FULLSCREEN_FSR=0 turns it off; WINE_FULLSCREEN_FSR_STRENGTH: 0 (sharpest) to 5 (softest), default 2.
export WINE_FULLSCREEN_FSR="${WINE_FULLSCREEN_FSR:-1}"'
fi
FSR_ENV="$FSR_ENV" perl -0pi -e 's/\@FSR\@/$ENV{FSR_ENV}/' "$RES/windsurf-wine"
chmod +x "$RES/windsurf-wine"
cp "$PKG_DIR/README.txt" "$RES/"

echo "==> Ad-hoc code signing"
codesign --force --deep -s - "$APP" 2>/dev/null

echo "==> Building .pkg"
SCRIPTS="$(mktemp -d)"
cat > "$SCRIPTS/postinstall" <<SH
#!/bin/bash
# Terminal commands: windsurf-wine$SUFFIX, windsurf-wineserver$SUFFIX
mkdir -p /usr/local/bin
ln -sf "/Applications/$NAME.app/Contents/Resources/windsurf-wine" /usr/local/bin/windsurf-wine$SUFFIX
ln -sf "/Applications/$NAME.app/Contents/Resources/windsurf-wine" /usr/local/bin/windsurf-wineserver$SUFFIX
exit 0
SH
chmod +x "$SCRIPTS/postinstall"
COMPONENTS="$(mktemp -d)/components.plist"
STAGE="$(mktemp -d)"; ditto "$APP" "$STAGE/$NAME.app"
pkgbuild --analyze --root "$STAGE" "$COMPONENTS" >/dev/null
plutil -replace 0.BundleIsRelocatable -bool NO "$COMPONENTS"
pkgbuild --compression latest --min-os-version 13.0 --root "$STAGE" --component-plist "$COMPONENTS" --install-location /Applications \
    --scripts "$SCRIPTS" --identifier "local.$ID.pkg" --version "$VERSION" \
    "$DIST/WindSurf-$VERSION-$VARIANT.pkg" >/dev/null
rm -rf "$SCRIPTS" "$STAGE" "$(dirname "$COMPONENTS")"

echo "==> Source patch (backup)"
( cd "$ROOT" && git add -N loader/vkprobe.c && git diff -- dlls loader > "$DIST/windsurf-vulkan-fallback.patch" ) || true

echo "==> App zip"
rm -f "$DIST/WindSurf-$VERSION-$VARIANT-app.zip"
( cd "$DIST" && ditto -c -k --sequesterRsrc --keepParent "$NAME.app" "WindSurf-$VERSION-$VARIANT-app.zip" )

du -sh "$APP" "$DIST/WindSurf-$VERSION-$VARIANT.pkg" "$DIST/WindSurf-$VERSION-$VARIANT-app.zip"
echo "Done: $DIST"
