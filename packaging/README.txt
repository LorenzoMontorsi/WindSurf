WindSurf — Wine 11.23 (sorgenti Sikarugir) per Mac Intel
============================================================

Cosa c'e' di speciale
- Patch "Vulkan -> OpenGL": prima di usare MoltenVK, Wine lo prova in un
  processo separato (wine-vkprobe). Se va in crash o si blocca (es. Intel HD 4000
  con OpenCore Legacy Patcher), Wine disattiva Vulkan e usa OpenGL invece di
  bloccarsi. WINE_VULKAN_PROBE=0 salta la prova.
- App autonoma: include freetype, gnutls, SDL2, MoltenVK e dipendenze.
  Non servono MacPorts ne' Homebrew.

Uso
- Doppio clic su un .exe/.msi (Apri con > WindSurf), oppure trascinalo
  sull'icona dell'app.
- Da Terminale (dopo l'installazione col .pkg):
    windsurf-wine programma.exe
    windsurf-wine winecfg
    windsurf-wineserver -k        (chiude tutti i processi Wine)
- Prefisso (il "disco C:"): ~/.windsurf-wine  — cambialo con WINEPREFIX=...

Disinstallazione
    sudo rm -rf "/Applications/WindSurf.app" /usr/local/bin/windsurf-wine /usr/local/bin/windsurf-wineserver
    rm -rf ~/.windsurf-wine        (solo se vuoi cancellare anche i programmi installati)
