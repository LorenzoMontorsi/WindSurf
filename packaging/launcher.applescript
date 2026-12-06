-- WindSurf: apre .exe / .msi / .bat con la Wine inclusa nell'app.
on runWine(args)
	set wineScript to quoted form of (POSIX path of (path to me) & "Contents/Resources/windsurf-wine")
	do shell script wineScript & " " & args & " > /dev/null 2>&1 &"
end runWine

on open theFiles
	repeat with f in theFiles
		set p to POSIX path of f
		set d to do shell script "dirname " & quoted form of p
		if p ends with ".msi" or p ends with ".MSI" then
			runWine("msiexec /i " & quoted form of p)
		else
			do shell script "cd " & quoted form of d & " && " & quoted form of (POSIX path of (path to me) & "Contents/Resources/windsurf-wine") & " start /unix " & quoted form of p & " > /dev/null 2>&1 &"
		end if
	end repeat
end open

on run
	set r to display dialog "WindSurf (Wine 11.23 con protezione Vulkan → OpenGL)" & return & return & "Trascina un .exe sull'icona, oppure:" buttons {"Annulla", "Configura (winecfg)", "Apri un .exe…"} default button 3 with title "WindSurf"
	set b to button returned of r
	if b is "Apri un .exe…" then
		set f to choose file with prompt "Scegli un programma Windows" of type {"exe", "msi", "bat", "com.microsoft.windows-executable"}
		open {f}
	else if b is "Configura (winecfg)" then
		runWine("winecfg")
	end if
end run
