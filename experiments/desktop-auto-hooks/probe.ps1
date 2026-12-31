# Antigravity hook used by the Desktop Auto experiment.
# It answers only for the exact marker command of the current run and stays silent otherwise.
# It never logs the user's message, the transcript, identifiers or the text of other commands.
$ErrorActionPreference = 'Stop'
$log = Join-Path $PSScriptRoot 'probe.log'
$utf8 = New-Object System.Text.UTF8Encoding($false)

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
        $answer = 'auto_approve'
    }

    $entry = [ordered]@{
        run     = [int]$run.run
        event   = [string]$payload.hookEventName
        tool    = [string]$payload.toolCall.name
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
