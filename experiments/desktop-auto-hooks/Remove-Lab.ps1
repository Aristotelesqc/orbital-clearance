# Removes the experiment folder and nothing else.
. (Join-Path $PSScriptRoot 'lab.ps1')
Write-Host (Remove-Lab (Join-Path $env:SystemDrive '\oc-lab'))
Write-Host 'In Antigravity, also remove the projects "project-native" and "project-hook" and their conversations.'
