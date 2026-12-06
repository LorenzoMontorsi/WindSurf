WindSurf — Wine 11.23 (Sikarugir sources) for Intel Macs
=========================================================

What's special
- "Vulkan -> OpenGL" patch: before using MoltenVK, Wine tests it in a
  separate process (wine-vkprobe). If MoltenVK crashes or hangs (for example
  on an Intel HD 4000 with OpenCore Legacy Patcher), Wine turns Vulkan off
  and uses OpenGL instead of freezing. Set WINE_VULKAN_PROBE=0 to skip the test.
- Self-contained app: it bundles freetype, gnutls, SDL2, MoltenVK and their
  dependencies. You don't need MacPorts or Homebrew.

Usage
- Double-click an .exe or .msi (Open With > WindSurf), or drop it onto the
  app icon.
- From the Terminal (after installing with the .pkg):
    windsurf-wine program.exe
    windsurf-wine winecfg
    windsurf-wineserver -k      (stops all Wine processes)
- Prefix (the Windows "C: drive"): ~/.windsurf-wine — set WINEPREFIX=... to change it.

Uninstall
    sudo rm -rf /Applications/WindSurf.app /usr/local/bin/windsurf-wine /usr/local/bin/windsurf-wineserver
    rm -rf ~/.windsurf-wine        (only if you also want to delete the installed programs)
