# Compiles the demo for Linux on Windows, without a Linux machine: only the data files. Result: <Out>\assets
# Add the program from the runtime's linux\runner.zip (runner -> GMRuntimeAtlas) to run it: see tools\linux\run_linux.sh
param([Parameter(Mandatory = $true)][string]$Out)
$name = 'GMRuntimeAtlas'
$repo = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
Remove-Item -Recurse -Force "$Out\cache", "$Out\assets", "$Out\project" -ErrorAction SilentlyContinue
$c = "$Out\cache"; $o = "$Out\assets"; New-Item -ItemType Directory -Force $c, $o | Out-Null
robocopy "$repo\source\GMRuntimeAtlas_gml" "$Out\project" /MIR /NFL /NDL /NJH /NJS /NP | Out-Null
$r = 'C:\ProgramData\GameMakerStudio2\Cache\runtimes\runtime-2024.14.4.268'
$u = (Get-ChildItem "$env:APPDATA\GameMakerStudio2" -Directory | Where-Object { Test-Path "$($_.FullName)\licence.plist" } | Select-Object -First 1).FullName
[IO.File]::WriteAllText("$o\options.ini", "[Linux]`r`nMachineType=`"x86_64`"`r`n")
$a = '/c', '/mv=1', '/zpex', '/iv=0', '/rv=0', '/bv=0', '/j=4', "/gn=$name", "/td=$c", "/cd=$c", "/rtp=$r", "/zpuf=$u", '/prefabs=', '/projecttool=', '/m=linux', '/tgt=128', '/nodnd', '/cfg=Default', "/o=$o", '/sh=True', "/optionsini=$o\options.ini", '/cvm', "/baseproject=$r\BaseProject\BaseProject.yyp", "$Out\project\$name.yyp"
$x = "$r\bin\assetcompiler\windows\x64\GMAssetCompiler.exe"
& $x @a "/preprocess=$c" *> "$Out\pre.log"
& $x @a '/bt=exe' '/rt=vm' '/arch=64' *> "$Out\compile.log"
if (-not (Test-Path "$o\$name.unx")) { 'LINUX COMPILE FAILED'; Get-Content "$Out\pre.log" -Tail 8; Get-Content "$Out\compile.log" -Tail 12; exit 1 }
Move-Item "$o\$name.unx" "$o\game.unx"
'linux compile ok'
