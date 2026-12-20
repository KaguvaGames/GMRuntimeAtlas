# From SSH: runs a script as a one-time scheduled task in the logged-in desktop session (a game started straight from
# SSH cannot open a window) and prints its output.  run_task.ps1 -Script <file.ps1> [-Arguments "<text>"] [-Work <folder>]
param([Parameter(Mandatory = $true)][string]$Script, [string]$Arguments = '', [string]$Work = 'C:\lxt\runtimeatlas\task', [string]$TaskName = 'gmx_runtimeatlas', [int]$Seconds = 900)
New-Item -ItemType Directory -Force $Work | Out-Null
$log = "$Work\task.log"; $done = "$Work\task.done"; $cmd = "$Work\task.cmd"; $wrap = "$Work\task_wrap.ps1"
Remove-Item $log, $done -ErrorAction SilentlyContinue
Set-Content -Path $wrap -Encoding ascii -Value "Start-Transcript -Path `"$log`" -Force | Out-Null`r`n& '$Script' $Arguments`r`nStop-Transcript | Out-Null`r`nSet-Content -Path `"$done`" -Value done"
Set-Content -Path $cmd -Encoding ascii -Value "@echo off`r`npowershell -NoProfile -ExecutionPolicy Bypass -File `"$wrap`""
schtasks /Create /TN $TaskName /TR "`"$cmd`"" /SC ONCE /ST 00:00 /RU $env:USERNAME /IT /F | Out-Null
schtasks /Run /TN $TaskName | Out-Null
$t0 = Get-Date
while (-not (Test-Path $done) -and ((Get-Date) - $t0).TotalSeconds -lt $Seconds) { Start-Sleep -Milliseconds 500 }
schtasks /Delete /TN $TaskName /F | Out-Null
if (Test-Path $log) { Get-Content $log | Select-Object -Skip 18 } else { 'TIMEOUT: no output (is anyone logged on?)' }
