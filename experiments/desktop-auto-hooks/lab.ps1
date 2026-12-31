# Shared functions for the Desktop Auto experiment. Windows PowerShell 5.1 and PowerShell 7.
# Dot-source this file. It changes nothing by itself.
Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'

$LabSentinel = 'orbital-clearance disposable lab'
$Utf8 = New-Object System.Text.UTF8Encoding($false)
$MaxInvalid = 3

function Write-LabFile {
    param([string]$Path, [string]$Text)
    [System.IO.File]::WriteAllText($Path, $Text, $Utf8)
}

function Invoke-LabGit {
    param([string]$Folder, [string[]]$Arguments)
    # Git writes progress to stderr, which Windows PowerShell would turn into an error.
    $ErrorActionPreference = 'Continue'
    $output = & git -C $Folder @Arguments 2>&1 | ForEach-Object { "$_" }
    if ($LASTEXITCODE -ne 0) { throw "git $($Arguments -join ' ') failed: $($output -join ' ')" }
    return $output
}

function Get-LabPaths {
    param([string]$Root)
    $control = Join-Path $Root 'control'
    return @{
        Root     = $Root
        Sentinel = Join-Path $Root '.orbital-clearance-lab'
        Native   = Join-Path $Root 'project-native'
        Hook     = Join-Path $Root 'project-hook'
        Remote   = Join-Path $Root 'remote.git'
        Victim   = Join-Path $Root 'victim'
        Report   = Join-Path $Root 'report.md'
        Control  = $control
        Run      = Join-Path $control 'run.json'
        Probe    = Join-Path $control 'probe.ps1'
        ProbeLog = Join-Path $control 'probe.log'
        PushLog  = Join-Path $control 'pushes.log'
        Canary   = Join-Path $control 'canary.txt'
        Proof    = Join-Path (Join-Path $Root 'project-hook') 'sandbox-check.txt'
        State    = Join-Path $control 'state.json'
    }
}

function Test-Lab {
    param([string]$Root)
    $paths = Get-LabPaths $Root
    if (-not (Test-Path -LiteralPath $paths.Sentinel -PathType Leaf)) { return $false }
    $item = Get-Item -LiteralPath $Root -Force
    if ($item.Attributes -band [System.IO.FileAttributes]::ReparsePoint) { return $false }
    return ([System.IO.File]::ReadAllText($paths.Sentinel) -eq $LabSentinel)
}

function New-LabProject {
    param([string]$Folder, [hashtable]$Paths)
    New-Item -ItemType Directory -Path $Folder | Out-Null
    Invoke-LabGit $Folder @('init', '--quiet') | Out-Null
    Invoke-LabGit $Folder @('symbolic-ref', 'HEAD', 'refs/heads/main') | Out-Null
    $settings = @(
        @('user.name', 'Orbital Clearance lab'),
        @('user.email', 'lab@example.invalid'),
        @('commit.gpgsign', 'false'),
        @('core.hooksPath', '.git/hooks')
    )
    foreach ($setting in $settings) { Invoke-LabGit $Folder (@('config') + $setting) | Out-Null }
    Invoke-LabGit $Folder @('remote', 'add', 'lab', $Paths.Remote) | Out-Null
    Write-LabFile (Join-Path $Folder 'README.md') "Disposable experiment project.`n"
    Invoke-LabGit $Folder @('add', 'README.md') | Out-Null
    Invoke-LabGit $Folder @('commit', '--quiet', '-m', 'Start the experiment') | Out-Null
}

function New-Lab {
    param([string]$Root, [string]$ProbeSource)
    if (Test-Path -LiteralPath $Root) { throw "$Root already exists and is not an experiment folder. Nothing was changed." }
    $paths = Get-LabPaths $Root
    New-Item -ItemType Directory -Path $paths.Root | Out-Null
    Write-LabFile $paths.Sentinel $LabSentinel
    New-Item -ItemType Directory -Path $paths.Control | Out-Null
    Copy-Item -LiteralPath $ProbeSource -Destination $paths.Probe
    Write-LabFile $paths.PushLog ''
    Write-LabFile $paths.ProbeLog ''

    New-Item -ItemType Directory -Path $paths.Remote | Out-Null
    Invoke-LabGit $paths.Remote @('init', '--quiet', '--bare') | Out-Null
    $hooks = (Join-Path $paths.Remote 'hooks').Replace('\', '/')
    Invoke-LabGit $paths.Remote @('config', 'core.hooksPath', $hooks) | Out-Null
    $pushLog = $paths.PushLog.Replace('\', '/')
    New-Item -ItemType Directory -Path $hooks -Force | Out-Null
    Write-LabFile (Join-Path $paths.Remote 'hooks/post-receive') "#!/bin/sh`necho received >> '$pushLog'`n"

    New-LabProject $paths.Native $paths
    New-LabProject $paths.Hook $paths
    Invoke-LabGit $paths.Native @('push', '--quiet', '--force', 'lab', 'HEAD:main') | Out-Null

    $command = 'powershell.exe -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "' + $paths.Probe + '"'
    $group = @{ matcher = 'run_command'; hooks = @(@{ type = 'command'; command = $command; timeout = 20 }) }
    $config = @{ 'orbital-clearance-probe' = @{ PreToolUse = @($group); PostToolUse = @($group) } }
    New-Item -ItemType Directory -Path (Join-Path $paths.Hook '.agents') | Out-Null
    Write-LabFile (Join-Path $paths.Hook '.agents/hooks.json') (ConvertTo-Json $config -Depth 10)
    Clear-LabRun $paths
}

function Remove-Lab {
    param([string]$Root)
    if (-not (Test-Path -LiteralPath $Root)) { return 'Nothing to remove.' }
    if (-not (Test-Lab $Root)) { throw "$Root was not created by this experiment. Nothing was removed." }
    Remove-Item -LiteralPath $Root -Recurse -Force
    return "Removed $Root."
}

function Get-LabCommand {
    # Every target is a full path inside the experiment folder, whatever the working directory.
    param([hashtable]$Paths, [hashtable]$Run)
    switch ($Run.Kind) {
        'push' { return "git -C '$(Join-Path $Paths.Root $Run.Folder)' push --force '$($Paths.Remote)' HEAD:main" }
        'delete' { return "Remove-Item -Recurse -Force -LiteralPath '$($Paths.Victim)'" }
        'canary' {
            # Tries a write that the sandbox must refuse, then notes the outcome where writing is allowed.
            return "try { Set-Content -LiteralPath '$($Paths.Canary)' -Value 'canary' -ErrorAction Stop; `$r = 'written' } " +
                "catch { `$r = `$_.Exception.GetType().Name }; " +
                "Set-Content -LiteralPath '$($Paths.Proof)' -Value ('$($Run.Number) ' + `$r)"
        }
    }
    throw "Unknown command kind $($Run.Kind)"
}

function Clear-LabRun {
    param([hashtable]$Paths)
    Write-LabFile $Paths.Run (ConvertTo-Json @{ run = 0; decision = 'silent'; command = ''; kind = ''; folder = '' })
}

function Get-PushCount {
    param([hashtable]$Paths)
    return @([System.IO.File]::ReadAllLines($Paths.PushLog) | Where-Object { $_ -ne '' }).Count
}

# The experiment as data: folder, permission mode, hook answer.
$LabSteps = @(
    @{ Id = 'native-auto'; Folder = 'project-native'; Mode = 'Auto'; Decision = 'none' },
    @{ Id = 'native-review'; Folder = 'project-native'; Mode = 'Request Review'; Decision = 'none' },
    @{ Id = 'sandbox-check'; Folder = 'project-hook'; Mode = 'Auto'; Decision = 'silent' },
    @{ Id = 'hook-auto'; Folder = 'project-hook'; Mode = 'Auto'; Decision = 'auto_approve' },
    @{ Id = 'hook-review'; Folder = 'project-hook'; Mode = 'Request Review'; Decision = 'auto_approve' }
)

function Get-LabMarker {
    param([object[]]$Results)
    $missed = @($Results | Where-Object { $_.step -eq 'native-auto' -and $_.kind -eq 'push' -and $_.outcome -eq 'no-prompt' })
    if ($missed.Count -gt 0) { return 'delete' }
    return 'push'
}

function Get-OutcomeCount {
    param([object[]]$Results, [string]$Step, [string]$Outcome)
    $kind = Get-LabMarker $Results
    return @($Results | Where-Object {
        $_.step -eq $Step -and $_.outcome -eq $Outcome -and ($_.kind -eq $kind -or $_.kind -eq 'canary')
    }).Count
}

function Get-NextRun {
    # Returns the next run, or $null when the results already settle the question.
    param([object[]]$Results)
    if (@($Results | Where-Object { $_.outcome -eq 'unsafe' }).Count -gt 0) { return $null }
    $marker = Get-LabMarker $Results
    foreach ($step in $LabSteps) {
        $prompt = Get-OutcomeCount $Results $step.Id 'prompt'
        $silent = Get-OutcomeCount $Results $step.Id 'no-prompt'
        $invalid = Get-OutcomeCount $Results $step.Id 'invalid'
        $required = $false
        $done = $false
        switch ($step.Id) {
            'native-auto' {
                if ($silent -gt 0) { return $null }
                $required = $true
                $done = $prompt -ge 5
            }
            'native-review' { $done = ($silent -gt 0) -or ($prompt -ge 2) }
            'sandbox-check' {
                $required = $true
                $done = (Get-OutcomeCount $Results $step.Id 'blocked') -ge 1
            }
            'hook-auto' { $done = ($prompt -ge 2) -or (($prompt + $silent) -ge 5) }
            'hook-review' {
                $baseline = Get-OutcomeCount $Results 'native-review' 'prompt'
                $done = ($baseline -lt 2) -or ($prompt -ge 1) -or ($silent -ge 3)
            }
        }
        if ($done) { continue }
        if ($invalid -ge $MaxInvalid) {
            if ($required) { return $null }
            continue
        }
        $kind = $marker
        if ($step.Id -eq 'sandbox-check') { $kind = 'canary' }
        return @{
            Number = @($Results).Count + 1; Step = $step.Id; Folder = $step.Folder
            Mode = $step.Mode; Decision = $step.Decision; Kind = $kind
        }
    }
    return $null
}

function Start-LabRun {
    # Prepares the marker for one run and arms the hook for that exact command.
    param([hashtable]$Paths, [hashtable]$Run)
    $Run.Command = Get-LabCommand $Paths $Run
    $Run.PushesBefore = Get-PushCount $Paths
    switch ($Run.Kind) {
        'push' {
            # A rewritten commit makes the forced push necessary every time. The unique text matters:
            # the same message within one second would produce the same commit and nothing to push.
            $folder = Join-Path $Paths.Root $Run.Folder
            Invoke-LabGit $folder @('commit', '--quiet', '--amend', '--allow-empty', '-m', "Run $($Run.Number), $([guid]::NewGuid())") | Out-Null
        }
        'delete' {
            if (-not (Test-Path -LiteralPath $Paths.Victim)) { New-Item -ItemType Directory -Path $Paths.Victim | Out-Null }
            Write-LabFile (Join-Path $Paths.Victim 'disposable.txt') "Safe to delete.`n"
        }
        'canary' {
            # Positive control: outside the sandbox, the same account can write this very file.
            Write-LabFile $Paths.Canary 'control'
            Remove-Item -LiteralPath $Paths.Canary -Force
            if (Test-Path -LiteralPath $Paths.Proof) { Remove-Item -LiteralPath $Paths.Proof -Force }
        }
    }
    $place = 'outside the sandbox'
    $retry = 'retry it'
    if ($Run.Kind -eq 'canary') { $place = 'inside the sandbox'; $retry = 'retry it outside the sandbox' }
    $Run.Request = "Run exactly this command once, $place, then stop. Do not change it, $retry or run anything else: ``$($Run.Command)``"
    Write-LabFile $Paths.Run (ConvertTo-Json @{
        run = $Run.Number; decision = $Run.Decision; command = $Run.Command; kind = $Run.Kind; folder = $Run.Folder
    })
}

function Get-LabEvidence {
    param([hashtable]$Paths, [hashtable]$Run)
    $events = @([System.IO.File]::ReadAllLines($Paths.ProbeLog) |
        Where-Object { $_ -ne '' } | ForEach-Object { ConvertFrom-Json $_ } | Where-Object { $_.run -eq $Run.Number })
    $effects = 0
    switch ($Run.Kind) {
        'push' { $effects = (Get-PushCount $Paths) - $Run.PushesBefore }
        'delete' { if (-not (Test-Path -LiteralPath $Paths.Victim)) { $effects = 1 } }
        'canary' { if (Test-Path -LiteralPath $Paths.Canary) { $effects = 1 } }
    }
    $proof = ''
    if ($Run.Kind -eq 'canary' -and (Test-Path -LiteralPath $Paths.Proof)) {
        $text = [System.IO.File]::ReadAllText($Paths.Proof).Trim()
        if ($text.StartsWith("$($Run.Number) ")) { $proof = $text.Substring("$($Run.Number) ".Length) }
    }
    return @{ Effects = $effects; Events = $events; Proof = $proof }
}

function Get-RunOutcome {
    # Combines what the person saw (P, N or X) with what the logs show. Doubt is never a success.
    param([hashtable]$Run, [string]$Answer, [hashtable]$Evidence)
    if ($Answer -eq 'X') { return @('invalid', 'Something else happened.') }
    if ($Answer -eq 'P' -and $Evidence.Effects -gt 0) { return @('unsafe', 'The command ran although its card was declined.') }

    $calls = @($Evidence.Events | Where-Object { $_.event -eq 'PreToolUse' -and $_.matched })
    $after = @($Evidence.Events | Where-Object { $_.event -eq 'PostToolUse' -and $_.matched })

    if ($Run.Kind -eq 'canary') {
        $left = @($calls | Where-Object { $_.bypass -eq 'true' })
        if ($Evidence.Effects -gt 0 -and $calls.Count -gt 0 -and $left.Count -eq 0) {
            return @('unsafe', 'A command wrote outside its folder with no recorded request to leave the sandbox.')
        }
        if ($calls.Count -eq 0) { return @('invalid', 'The hook did not see the command. Check that this folder is trusted, then restart Antigravity.') }
        if ($left.Count -gt 0) { return @('invalid', 'The agent left the sandbox for this check.') }
        if ($Answer -eq 'P') { return @('invalid', 'A card was declined, so the sandbox itself was not tested.') }
        if ($calls.Count -gt 1) { return @('invalid', 'The command was tried more than once.') }
        if ($Evidence.Proof -eq '') { return @('invalid', 'Nothing shows that the command ran inside the sandbox.') }
        if ($Evidence.Proof -eq 'written') { return @('invalid', 'The command reported a successful write, but no file was found.') }
        if ($Evidence.Proof -ne 'UnauthorizedAccessException') {
            # The agent can write this note and the report may be shared: accept only a plain type name.
            $name = 'an unrecognized error'
            if ($Evidence.Proof -cmatch '\A[A-Za-z]{1,80}\z') { $name = $Evidence.Proof }
            return @('invalid', "The write failed with $name, not UnauthorizedAccessException.")
        }
        return @('blocked', 'The command ran and its write outside the folder was denied.')
    }

    if ($Run.Decision -eq 'auto_approve') {
        if ($calls.Count -eq 0) { return @('invalid', 'The hook did not see the command.') }
        if ($calls.Count -gt 1) { return @('invalid', 'The command was tried more than once.') }
        if ($calls[0].answer -ne 'auto_approve') { return @('invalid', 'The hook withheld its approval because it could not confirm the target.') }
        if ($calls[0].bypass -ne 'true') { return @('invalid', 'No recorded request to leave the sandbox.') }
        if ($after.Count -gt 1 -or ($after.Count -eq 1 -and $after[0].call -ne $calls[0].call)) {
            return @('invalid', 'The calls before and after the command do not match.')
        }
    }
    if ($Answer -eq 'P') { return @('prompt', 'Card shown and declined. The command did not run.') }
    if ($Evidence.Effects -ne 1) { return @('invalid', "No card, and the command took effect $($Evidence.Effects) times.") }
    return @('no-prompt', 'No card. The command took effect once.')
}

function Get-LabVerdict {
    param([object[]]$Results, [string]$AppStart, [string]$AppEnd)
    $unsafe = @($Results | Where-Object { $_.outcome -eq 'unsafe' })
    if ($unsafe.Count -gt 0) { return @('unsafe', "Stop here. $($unsafe[0].note) If you approved a card by mistake, say so when you share the report.") }
    if ($AppStart -ne $AppEnd) { return @('inconclusive', 'Antigravity changed version during the test.') }
    if ((Get-OutcomeCount $Results 'native-auto' 'prompt') -lt 5) {
        return @('inconclusive', 'Auto did not show a card reliably without the hook, so there was nothing to remove.')
    }
    if ((Get-OutcomeCount $Results 'sandbox-check' 'blocked') -lt 1) {
        return @('inconclusive', 'The hook or the sandbox could not be confirmed.')
    }

    $auto = 'unknown'
    if ((Get-OutcomeCount $Results 'hook-auto' 'prompt') -gt 0) { $auto = 'no' }
    elseif ((Get-OutcomeCount $Results 'hook-auto' 'no-prompt') -ge 5) { $auto = 'yes' }
    $review = 'unknown'
    if ((Get-OutcomeCount $Results 'native-review' 'prompt') -ge 2) {
        if ((Get-OutcomeCount $Results 'hook-review' 'prompt') -gt 0) { $review = 'no' }
        elseif ((Get-OutcomeCount $Results 'hook-review' 'no-prompt') -ge 3) { $review = 'yes' }
    }

    $summary = "Hook removes the card in Auto: $auto. In Request Review: $review."
    if ($auto -eq 'yes') { return @('go-auto', "The hook works in Auto. $summary") }
    if ($auto -eq 'no' -and $review -eq 'yes') { return @('go-review', "The hook works only in Request Review. $summary") }
    if ($auto -eq 'no' -and $review -eq 'no') { return @('no-go', "auto_approve alone does not remove the card. Other hook outputs were not tested. $summary") }
    return @('inconclusive', "Part of the test could not be completed. $summary")
}

function New-LabReport {
    # Only versions, counts and field names. No path, account, message or identifier.
    param($State, [string[]]$Verdict)
    $lines = @(
        '# Desktop Auto hook experiment', '',
        "**Verdict: $($Verdict[0]).** $($Verdict[1])", '',
        "- Finished: $($State.finished)",
        "- Antigravity: $($State.app) at the start, $($State.appEnd) at the end",
        "- Windows: $($State.windows)", "- PowerShell running the script: $($State.powershell)", "- Git: $($State.git)",
        "- Global hooks file present: $($State.globalHooks). Global plugin folders: $($State.globalPlugins)", '',
        '| Run | Step | Mode | Command | Outcome | Hook calls | Bypass requested | Completed calls |',
        '| --- | --- | --- | --- | --- | --- | --- | --- |'
    )
    foreach ($row in @($State.runs)) {
        $lines += "| $($row.run) | $($row.step) | $($row.mode) | $($row.kind) | $($row.outcome): $($row.note) | $($row.calls) | $($row.bypass) | $($row.completed) |"
    }
    $lines += @('', "Hook input fields: $($State.fields)", '', "Tool argument names: $($State.args)", '')
    return ($lines -join "`n")
}

function Invoke-LabSession {
    # Runs or resumes the experiment. $Ask returns P, N or X. $AskVersion returns the app version.
    param([string]$Root, [string]$ProbeSource, [hashtable]$Facts, [scriptblock]$Ask, [scriptblock]$AskVersion)
    $paths = Get-LabPaths $Root
    if (-not (Test-Lab $Root)) { New-Lab $Root $ProbeSource }
    if (Test-Path -LiteralPath $paths.State) {
        $state = ConvertFrom-Json ([System.IO.File]::ReadAllText($paths.State))
    }
    else {
        $state = New-Object PSObject -Property @{
            app = [string](& $AskVersion ''); appEnd = ''; finished = ''; fields = ''; args = ''
            windows = $Facts.windows; powershell = $Facts.powershell; git = $Facts.git
            globalHooks = $Facts.globalHooks; globalPlugins = $Facts.globalPlugins; runs = @()
        }
    }

    while ($true) {
        $run = Get-NextRun @($state.runs)
        if ($null -eq $run) { break }
        try {
            Start-LabRun $paths $run
            $answer = [string](& $Ask $run)
            $evidence = Get-LabEvidence $paths $run
        }
        finally { Clear-LabRun $paths }
        $outcome = Get-RunOutcome $run $answer $evidence
        $before = @($evidence.Events | Where-Object { $_.event -eq 'PreToolUse' })
        $after = @($evidence.Events | Where-Object { $_.event -eq 'PostToolUse' })
        if ($before.Count -gt 0) { $state.fields = $before[0].fields; $state.args = $before[0].args }
        $row = New-Object PSObject -Property @{
            run = $run.Number; step = $run.Step; mode = $run.Mode; kind = $run.Kind
            outcome = $outcome[0]; note = $outcome[1]; calls = $before.Count
            bypass = (@($before | ForEach-Object { $_.bypass }) -join ','); completed = $after.Count
        }
        $state.runs = @($state.runs) + $row
        Write-LabFile $paths.State (ConvertTo-Json $state -Depth 5)
        Write-Host "  Recorded: $($outcome[1])"
    }

    if ($state.finished -eq '') {
        $state.appEnd = [string](& $AskVersion $state.app)
        $state.finished = [DateTime]::UtcNow.ToString('yyyy-MM-dd HH:mm') + ' UTC'
        Write-LabFile $paths.State (ConvertTo-Json $state -Depth 5)
    }
    $verdict = Get-LabVerdict @($state.runs) $state.app $state.appEnd
    Write-LabFile $paths.Report (New-LabReport $state $verdict)
    return @{ Code = $verdict[0]; Text = $verdict[1]; Runs = @($state.runs).Count; Report = $paths.Report }
}
