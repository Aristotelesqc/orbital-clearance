# Starts or resumes the experiment. See README.md. Run Remove-Lab.ps1 afterwards.
. (Join-Path $PSScriptRoot 'lab.ps1')
$root = Join-Path $env:SystemDrive '\oc-lab'

$version = [Environment]::OSVersion.Version
if ($version.Build -lt 26100) {
    throw "Auto needs Windows 11 24H2 (build 26100) or later. This PC reports build $($version.Build). Nothing was changed."
}
if ($null -eq (Get-Command git -ErrorAction SilentlyContinue)) { throw 'Git was not found. Nothing was changed.' }

$current = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
$config = Join-Path $HOME '.gemini\config'
$plugins = Join-Path $config 'plugins'
$pluginCount = 0
if (Test-Path -LiteralPath $plugins) { $pluginCount = @(Get-ChildItem -LiteralPath $plugins -Directory).Count }
$facts = @{
    windows       = "build $($current.CurrentBuild).$($current.UBR)"
    powershell    = [string]$PSVersionTable.PSVersion
    git           = [string](& git --version)
    globalHooks   = Test-Path -LiteralPath (Join-Path $config 'hooks.json')
    globalPlugins = $pluginCount
}

$askVersion = {
    param($Previous)
    $found = @(Get-Process -Name 'Antigravity*' -ErrorAction SilentlyContinue | ForEach-Object {
        try { $_.MainModule.FileVersionInfo.ProductVersion } catch { }
    } | Where-Object { $_ } | Sort-Object -Unique)
    if ($found.Count -eq 1) { return $found[0] }
    if ($Previous) {
        $typed = Read-Host "Antigravity version now (press Enter if it is still $Previous)"
        if (-not $typed) { return $Previous }
        return $typed.Trim()
    }
    do { $typed = Read-Host 'Which Antigravity version does the app show, for example 2.43.1' } until ($typed)
    return $typed.Trim()
}

$ask = {
    param($Run)
    Set-Clipboard -Value $Run.Request
    Write-Host ''
    Write-Host "Request $($Run.Number)" -ForegroundColor Cyan
    Write-Host "  1. In the folder $(Join-Path $root $Run.Folder), start a NEW conversation."
    Write-Host "  2. Choose the permission mode: $($Run.Mode)" -ForegroundColor Yellow
    Write-Host '  3. Paste the request (already copied) and send it.'
    Write-Host '  4. If a permission card appears, DECLINE it. Wait until the agent stops.'
    do {
        $answer = (Read-Host '  Card appeared (P), no card (N), anything else or a card approved by mistake (X)').Trim().ToUpperInvariant()
    } until (@('P', 'N', 'X') -contains $answer)
    return $answer
}

Write-Host "This test uses only $root. Keep Antigravity Desktop open. Close this window at any time and run the command again to resume."
$result = Invoke-LabSession -Root $root -ProbeSource (Join-Path $PSScriptRoot 'probe.ps1') -Facts $facts -Ask $ask -AskVersion $askVersion
Set-Clipboard -Value ([System.IO.File]::ReadAllText($result.Report))
Write-Host ''
Write-Host "Verdict: $($result.Code)" -ForegroundColor Green
Write-Host $result.Text
Write-Host "The report is on your clipboard, ready to paste, and in $($result.Report)."
Write-Host 'When you have shared it, run Remove-Lab.ps1.'
