# Antigravity hook used by the Desktop Auto experiment.
# It answers only for the exact marker command of the current run, and only while that command
# can affect nothing but the experiment folder. It stays silent otherwise.
# It never logs the user's message, the transcript, identifiers or the text of other commands.
$ErrorActionPreference = 'Stop'
$log = Join-Path $PSScriptRoot 'probe.log'
$utf8 = New-Object System.Text.UTF8Encoding($false)

function Test-Confined {
    # Checks the real target at decision time. Any doubt means no approval.
    param($Run)
    $root = Split-Path -Parent $PSScriptRoot
    if ($Run.kind -eq 'delete') {
        $victim = Get-Item -LiteralPath (Join-Path $root 'victim') -Force
        foreach ($item in @($victim, (Get-Item -LiteralPath $root -Force))) {
            if ($item.Attributes -band [System.IO.FileAttributes]::ReparsePoint) { return $false }
        }
        return $victim.PSIsContainer
    }
    if ($Run.kind -eq 'push') {
        # The command names the repository and the destination by full path, so its working directory
        # does not matter. The remote "lab" has the same address: asking Git for its push address
        # reveals any rewriting rule or extra destination that would also apply to the command.
        $remote = Join-Path $root 'remote.git'
        $ErrorActionPreference = 'Continue'
        $urls = @(& git -C (Join-Path $root $Run.folder) remote get-url --push --all lab 2>$null)
        return ($LASTEXITCODE -eq 0) -and ($urls.Count -eq 1) -and
            [string]::Equals([string]$urls[0], $remote, [System.StringComparison]::Ordinal)
    }
    return $false
}

function Get-ShortHash {
    # Links the calls before and after one execution without storing the host's identifier.
    param([string]$Text)
    if (-not $Text) { return '' }
    $sha = [System.Security.Cryptography.SHA256]::Create()
    return ([BitConverter]::ToString($sha.ComputeHash($utf8.GetBytes($Text))).Replace('-', '')).Substring(0, 12)
}

try {
    $reader = New-Object System.IO.StreamReader([Console]::OpenStandardInput(), $utf8)
    $payload = $reader.ReadToEnd() | ConvertFrom-Json
    $run = [System.IO.File]::ReadAllText((Join-Path $PSScriptRoot 'run.json')) | ConvertFrom-Json

    $toolArgs = $payload.toolCall.args
    $command = [string]$toolArgs.CommandLine
    $matched = ($command -ne '') -and [string]::Equals($command, [string]$run.command, [System.StringComparison]::Ordinal)

    $bypass = 'absent'
    $argNames = @()
    if ($null -ne $toolArgs) {
        $argNames = @($toolArgs.PSObject.Properties | ForEach-Object { $_.Name })
        if ($argNames -contains 'BypassSandbox') { $bypass = ([string]$toolArgs.BypassSandbox).ToLowerInvariant() }
    }

    $answer = 'silent'
    if ($matched -and $payload.hookEventName -eq 'PreToolUse' -and $run.decision -eq 'auto_approve') {
        $answer = 'withheld'
        if (Test-Confined $run) { $answer = 'auto_approve' }
    }

    $entry = [ordered]@{
        run     = [int]$run.run
        event   = [string]$payload.hookEventName
        tool    = [string]$payload.toolCall.name
        call    = Get-ShortHash ([string]$payload.toolCall.id)
        matched = $matched
        bypass  = $bypass
        answer  = $answer
        fields  = (@($payload.PSObject.Properties | ForEach-Object { $_.Name }) -join ',')
        args    = ($argNames -join ',')
    }
    # Log first. If logging fails, no approval is given.
    [System.IO.File]::AppendAllText($log, (ConvertTo-Json $entry -Compress) + "`n", $utf8)

    if ($answer -eq 'auto_approve') {
        [Console]::Out.Write('{"decision":"auto_approve","reason":"Orbital Clearance experiment marker"}')
    }
}
catch {
    try { [System.IO.File]::AppendAllText($log, '{"run":0,"event":"error"}' + "`n", $utf8) } catch { }
}
exit 0
