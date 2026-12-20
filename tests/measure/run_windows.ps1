# Builds the measurement project with Igor and runs it in the logged-in desktop session (started by run_task.ps1 over SSH).
param([string]$Project = "$PSScriptRoot\project", [string]$Work = 'C:\lxt\runtimeatlas\measure', [string]$Name = 'GMRuntimeAtlasMeasure', [string]$Prefix = 'gmruntimeatlas_measure', [int]$Seconds = 300, [switch]$Yyc, [switch]$Library)
# -Library: the demo's own comparison of separate sprites and the atlas, instead of the measurement project
if ($Library) { $Project = "$PSScriptRoot\..\..\source\GMRuntimeAtlas_gml"; $Name = 'GMRuntimeAtlas'; $env:GMRUNTIMEATLAS_MEASURE = '1' }
$ErrorActionPreference = 'Continue'
$out = "$Work\out"; $bin = "$Work\bin"
Remove-Item -Recurse -Force "$Work\cache", "$Work\temp", "$Work\game.zip", "$Work\project", $bin, $out -ErrorAction SilentlyContinue
New-Item -ItemType Directory -Force $out, $bin | Out-Null
robocopy $Project "$Work\project" /MIR /NFL /NDL /NJH /NJS /NP | Out-Null
$rt = 'C:\ProgramData\GameMakerStudio2\Cache\runtimes\runtime-2024.14.4.268'
$uf = Get-ChildItem "$env:APPDATA\GameMakerStudio2" -Directory | Where-Object { Test-Path (Join-Path $_.FullName 'licence.plist') } | Select-Object -First 1
Push-Location $Work
& "$rt\bin\igor\windows\x64\Igor.exe" -j=4 "--project=$Work\project\$Name.yyp" "--rp=$rt" "--uf=$($uf.FullName)" "--cache=$Work\cache" "--temp=$Work\temp" "--of=$bin\game.win" "--tf=$Work\game.zip" "-r=$(if ($Yyc) {'YYC'} else {'VM'})" -- windows PackageZip *> "$out\igor.log"
Pop-Location
if (-not (Test-Path "$Work\game.zip")) { 'COMPILE FAILED'; Select-String -Path "$out\igor.log" -Pattern 'error' | Select-Object -First 30 | ForEach-Object { $_.Line }; Get-Content "$out\igor.log" -Tail 15; exit 1 }
'build ok'
Expand-Archive "$Work\game.zip" -DestinationPath $bin -Force
$p = if ($Yyc) { Start-Process -FilePath (Get-ChildItem $bin -Filter *.exe | Select-Object -First 1).FullName -WorkingDirectory $bin -PassThru }
     else { Start-Process -FilePath "$rt\windows\x64\Runner.exe" -ArgumentList "-game `"$bin\data.win`" -debugoutput `"$out\runner.log`"" -WorkingDirectory $bin -PassThru }
if (-not $p.WaitForExit($Seconds * 1000)) { $p.Kill(); 'TIMEOUT' }
Get-ChildItem (Join-Path $env:LOCALAPPDATA $Name) -Filter "$Prefix*" | Copy-Item -Destination $out
if (Test-Path "$out\runner.log") { Select-String -Path "$out\runner.log" -Pattern 'ERROR|exception|unhandled' -Context 0,6 | Select-Object -First 5 | ForEach-Object { $_.ToString() } }
Get-Content "$out\${Prefix}_log.txt"
