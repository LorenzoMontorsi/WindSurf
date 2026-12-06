-- WindSurf: opens .exe / .msi / .bat files with the Wine bundled in the app.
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
	set r to display dialog "WindSurf (Wine 11.23 with Vulkan → OpenGL fallback)" & return & return & "Drop an .exe onto the icon, or:" buttons {"Cancel", "Configure (winecfg)", "Open an .exe…"} default button 3 cancel button 1 with title "WindSurf"
	set b to button returned of r
	if b is "Open an .exe…" then
		set f to choose file with prompt "Choose a Windows program" of type {"exe", "msi", "bat", "com.microsoft.windows-executable"}
		open {f}
	else if b is "Configure (winecfg)" then
		runWine("winecfg")
	end if
end run
