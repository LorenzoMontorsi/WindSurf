#!/bin/bash
# Builds a self-contained "WindSurf.app" and the installer .pkg in dist/.
# Usage: packaging/build-package.sh   (after "make install" in build/)
set -euo pipefail
PKG_DIR="$(cd "$(dirname "$0")" && pwd)"
# Wine source tree (with build/ and install/): defaults to the folder above packaging/
ROOT="${WINE_SRC:-$(cd "$PKG_DIR/.." && pwd)}"
DIST="${DIST:-$ROOT/dist}"
INSTALL="$ROOT/install"
VERSION="$(sed 's/Wine version //' "$ROOT/VERSION")"
APP="$DIST/WindSurf.app"
RES="$APP/Contents/Resources"
EXT_LIBS=(/opt/local/lib/libfreetype.6.dylib /opt/local/lib/libgnutls.30.dylib
          /opt/local/lib/libSDL2-2.0.0.dylib /usr/local/opt/molten-vk/lib/libMoltenVK.dylib)
STRIP_PE=/opt/local/bin/x86_64-w64-mingw32-strip

echo "==> Wine $VERSION"
rm -rf "$DIST"; mkdir -p "$DIST"

echo "==> App (AppleScript)"
osacompile -o "$APP" "$PKG_DIR/launcher.applescript"
PL="$APP/Contents/Info.plist"
plutil -replace CFBundleIdentifier -string local.windsurf.app "$PL"
plutil -replace CFBundleName -string "WindSurf" "$PL"
plutil -replace CFBundleShortVersionString -string "$VERSION" "$PL"
plutil -replace CFBundleDocumentTypes -json '[{"CFBundleTypeName":"Windows program","CFBundleTypeRole":"Viewer","LSHandlerRank":"Alternate","LSItemContentTypes":["com.microsoft.windows-executable","com.microsoft.windows-dynamic-link-library","com.microsoft.msi-installer"],"CFBundleTypeExtensions":["exe","msi","bat"]}]' "$PL"
cp "$PKG_DIR/icon/WindSurf.icns" "$RES/applet.icns"

echo "==> Copying Wine (without headers and man pages)"
mkdir -p "$RES/wine"
rsync -a --exclude include --exclude share/man "$INSTALL/" "$RES/wine/"

echo "==> Stripping debug symbols"
find "$RES/wine/lib/wine/x86_64-windows" -type f \( -name '*.dll' -o -name '*.exe' -o -name '*.sys' -o -name '*.drv' -o -name '*.cpl' -o -name '*.ocx' -o -name '*.acm' -o -name '*.ax' -o -name '*.ds' -o -name '*.tlb' -o -name '*.msstyles' \) \
    -exec "$STRIP_PE" --strip-debug {} + 2>/dev/null || true
find "$RES/wine/lib/wine/x86_64-unix" "$RES/wine/bin" -type f -perm +111 -exec sh -c 'file "$1" | grep -q Mach-O && strip -S "$1"' _ {} \; 2>/dev/null || true
find "$RES/wine/lib/wine/x86_64-unix" -name '*.so' -exec strip -S {} \; 2>/dev/null || true

echo "==> Bundling external libraries (MacPorts / MoltenVK)"
LIBDIR="$RES/wine/lib/external"
mkdir -p "$LIBDIR"
python3 -I - "$LIBDIR" "${EXT_LIBS[@]}" <<'PY'
import os, shutil, subprocess, sys
dest, roots = sys.argv[1], sys.argv[2:]
def deps(p):
    out = subprocess.run(['otool', '-L', p], capture_output=True, text=True, check=True).stdout.splitlines()[1:]
    return [l.strip().split(' (')[0] for l in out]
def external(d): return d.startswith('/opt/local/') or d.startswith('/usr/local/')
seen, todo = {}, list(roots)
while todo:
    ref = todo.pop()
    name = os.path.basename(ref)
    if name in seen: continue
    seen[name] = os.path.realpath(ref)
    todo += [d for d in deps(seen[name]) if external(d)]
for name, src in seen.items():
    dst = os.path.join(dest, name)
    shutil.copyfile(src, dst); os.chmod(dst, 0o755)
    cmd = ['install_name_tool', '-id', '@loader_path/' + name]
    for d in deps(src):
        if external(d): cmd += ['-change', d, '@loader_path/' + os.path.basename(d)]
    subprocess.run(cmd + [dst], check=True, stderr=subprocess.DEVNULL)
    subprocess.run(['strip', '-S', dst], stderr=subprocess.DEVNULL)
    subprocess.run(['codesign', '--force', '-s', '-', dst], check=True, stderr=subprocess.DEVNULL)
    left = [d for d in deps(dst) if external(d)]
    if left: sys.exit(f'{name}: external dependencies left: {left}')
print(f'   {len(seen)} libraries bundled')
PY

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
case "$(basename "$SELF")" in
    windsurf-wineserver) exec "$RES/wine/bin/wineserver" "$@" ;;
    *) exec "$RES/wine/bin/wine" "$@" ;;
esac
SH
chmod +x "$RES/windsurf-wine"
cp "$PKG_DIR/README.txt" "$RES/"

echo "==> Ad-hoc code signing"
codesign --force --deep -s - "$APP" 2>/dev/null

echo "==> Building .pkg"
SCRIPTS="$(mktemp -d)"
cat > "$SCRIPTS/postinstall" <<'SH'
#!/bin/bash
# Terminal commands: windsurf-wine, windsurf-wineserver
mkdir -p /usr/local/bin
ln -sf "/Applications/WindSurf.app/Contents/Resources/windsurf-wine" /usr/local/bin/windsurf-wine
ln -sf "/Applications/WindSurf.app/Contents/Resources/windsurf-wine" /usr/local/bin/windsurf-wineserver
exit 0
SH
chmod +x "$SCRIPTS/postinstall"
COMPONENTS="$(mktemp -d)/components.plist"
pkgbuild --analyze --root "$DIST" "$COMPONENTS" >/dev/null
plutil -replace 0.BundleIsRelocatable -bool NO "$COMPONENTS"
STAGE="$(mktemp -d)"; ditto "$APP" "$STAGE/WindSurf.app"
pkgbuild --compression latest --min-os-version 13.0 --root "$STAGE" --component-plist "$COMPONENTS" --install-location /Applications \
    --scripts "$SCRIPTS" --identifier local.windsurf.pkg --version "$VERSION" \
    "$DIST/WindSurf-$VERSION.pkg" >/dev/null
rm -rf "$SCRIPTS" "$STAGE" "$(dirname "$COMPONENTS")"

echo "==> Source patch (backup)"
( cd "$ROOT" && git add -N loader/vkprobe.c && git diff -- dlls loader > "$DIST/windsurf-vulkan-fallback.patch" ) || true

du -sh "$APP" "$DIST"/*.pkg
echo "Done: $DIST"
