# Builds the web demo, the web measurement and the Linux data files, one after the other: build_all.ps1 <work folder>
param([Parameter(Mandatory = $true)][string]$Work)
$repo = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
& "$repo\tools\windows\build_linux.ps1" -Out "$Work\linux"
& "$repo\tools\build_web.ps1" -Project "$repo\source\GMRuntimeAtlas_gml" -Work "$Work\webtest"
& "$repo\tools\build_web.ps1" -Project "$repo\tests\measure\project" -Work "$Work\webmeasure"
