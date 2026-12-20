# Builds a project of this repo for HTML5 with Igor, from a copy. Result: <Work>\site\index.html
param([Parameter(Mandatory = $true)][string]$Project, [Parameter(Mandatory = $true)][string]$Work)
$yyp = Get-ChildItem $Project -Filter *.yyp | Select-Object -First 1
Remove-Item -Recurse -Force "$Work\cache", "$Work\temp", "$Work\build", "$Work\project", "$Work\site" -ErrorAction SilentlyContinue
New-Item -ItemType Directory -Force "$Work\build" | Out-Null
robocopy $Project "$Work\project" /MIR /NFL /NDL /NJH /NJS /NP | Out-Null
$rt = 'C:\ProgramData\GameMakerStudio2\Cache\runtimes\runtime-2024.14.4.268'
$uf = Get-ChildItem "$env:APPDATA\GameMakerStudio2" -Directory | Where-Object { Test-Path (Join-Path $_.FullName 'licence.plist') } | Select-Object -First 1
$zip = "$Work\build\web.zip"
Push-Location $Work
& "$rt\bin\igor\windows\x64\Igor.exe" -j=4 "--project=$Work\project\$($yyp.Name)" "--rp=$rt" "--uf=$($uf.FullName)" "--cache=$Work\cache" "--temp=$Work\temp" "--of=$zip" "--tf=$zip" -r=VM -- HTML5 zip *> "$Work\igor_web.log"
Pop-Location
if (-not (Test-Path $zip)) { 'HTML5 COMPILE FAILED'; Select-String -Path "$Work\igor_web.log" -Pattern 'error' | Select-Object -First 20 | ForEach-Object { $_.Line }; Get-Content "$Work\igor_web.log" -Tail 12; exit 1 }
Expand-Archive $zip -DestinationPath "$Work\site" -Force
# GameMaker's page leaves a small gap under the canvas, which gives a full-window game scroll bars
$page = "$Work\site\index.html"
[IO.File]::WriteAllText($page, [IO.File]::ReadAllText($page).Replace('canvas {', 'canvas { display: block;'))
'html5 build ok'
