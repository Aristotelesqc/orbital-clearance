# Checks the experiment scripts without Antigravity. Windows only, no dependency.
# A simulated host starts the real hook through cmd.exe and runs the real marker command.
# The last section uses C:\oc-lab and refuses to start if that folder exists.
$here = Split-Path -Parent $PSScriptRoot
. (Join-Path $here 'lab.ps1')
$probe = Join-Path $here 'probe.ps1'
$temp = [System.IO.Path]::GetTempPath()
if ($temp.Contains("'")) { throw 'The temporary folder path contains an apostrophe, which the generated commands do not support. Set TEMP and TMP to another folder.' }
$base = Join-Path $temp ('oc lab ' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $base | Out-Null
$failures = New-Object System.Collections.Generic.List[string]
$checks = 0

function Assert-Equal {
    param($Expected, $Actual, [string]$Name)
    $script:checks++
    if ("$Expected" -cne "$Actual") {
        $failures.Add($Name)
        Write-Host "::error::$Name. Expected [$Expected], got [$Actual]"
    }
}

function Assert-Throws {
    param([scriptblock]$Action, [string]$Name)
    $threw = $false
    try { & $Action | Out-Null } catch { $threw = $true }
    Assert-Equal $true $threw $Name
}

function Invoke-Process {
    param([string]$File, [string]$Arguments, [string]$InputText, [string]$Folder)
    $info = New-Object System.Diagnostics.ProcessStartInfo
    $info.FileName = $File
    $info.Arguments = $Arguments
    $info.WorkingDirectory = $Folder
    $info.UseShellExecute = $false
    $info.RedirectStandardInput = $true
    $info.RedirectStandardOutput = $true
    $process = [System.Diagnostics.Process]::Start($info)
    $bytes = $Utf8.GetBytes($InputText)
    $process.StandardInput.BaseStream.Write($bytes, 0, $bytes.Length)
    $process.StandardInput.Close()
    $output = $process.StandardOutput.ReadToEnd()
    $process.WaitForExit()
    return @{ Output = $output; Code = $process.ExitCode }
}

function Invoke-Hook {
    # Uses the command written in hooks.json, started the way the documentation describes.
    param([hashtable]$Paths, [string]$Command, [string]$Bypass, [string]$HookEvent = 'PreToolUse', [switch]$NoCall)
    $config = ConvertFrom-Json ([System.IO.File]::ReadAllText((Join-Path $Paths.Hook '.agents/hooks.json')))
    $line = $config.'orbital-clearance-probe'.$HookEvent[0].hooks[0].command
    $toolArgs = @{ CommandLine = $Command; WaitMsBeforeAsync = 5000 }
    if ($Bypass) { $toolArgs.BypassSandbox = ($Bypass -eq 'true') }
    $payload = @{
        hookEventName = $HookEvent; conversationId = 'secret-conversation'; lastUserInput = 'secret message'
        toolCall = @{ id = 'secret-call'; name = 'run_command'; args = $toolArgs }; stepIdx = 1
    }
    if ($NoCall) { $payload.Remove('toolCall') }
    return Invoke-Process 'cmd.exe' "/d /s /c `"$line`"" (ConvertTo-Json $payload -Depth 5) $Paths.Hook
}

function Invoke-Marker {
    param([hashtable]$Paths, [hashtable]$Run, [string]$Folder = $Paths.Root)
    $result = Invoke-Process 'powershell.exe' "-NoProfile -NonInteractive -Command `"$($Run.Command)`"" '' $Folder
    Assert-Equal 0 $result.Code "Marker $($Run.Kind) exits cleanly"
}

function Invoke-Sandboxed {
    # Stands in for the sandbox: the control folder refuses new files while the command runs.
    param([hashtable]$Paths, [hashtable]$Run)
    & icacls $Paths.Control /deny "${env:USERNAME}:(WD)" | Out-Null
    try { Invoke-Marker $Paths $Run }
    finally { & icacls $Paths.Control /remove:d $env:USERNAME | Out-Null }
}

function New-Call {
    param([string]$Bypass, [string]$Answer, [string]$Call = 'a', [string]$HookEvent = 'PreToolUse')
    return New-Object PSObject -Property @{ event = $HookEvent; matched = $true; bypass = $Bypass; answer = $Answer; call = $Call }
}

function Get-Classified {
    param([string]$Kind, [string]$Answer, [int]$Effects, [object[]]$Events, [string]$Proof = '')
    $decision = 'auto_approve'
    if ($Kind -eq 'canary') { $decision = 'silent' }
    return (Get-RunOutcome @{ Kind = $Kind; Decision = $decision } $Answer @{ Effects = $Effects; Events = $Events; Proof = $Proof })[0]
}

function New-Root { return (Join-Path $base ([guid]::NewGuid().ToString('N'))) }

$approval = '{"decision":"auto_approve","reason":"Orbital Clearance experiment marker"}'
$facts = @{ windows = 'build 26100.1'; powershell = 'test'; git = 'test'; globalHooks = $false; globalPlugins = 0 }

function Invoke-Scenario {
    # $Simulated describes the pretend host. Returns the session result.
    param([string]$Name, [hashtable]$Simulated, [string]$ExpectedCode, [int]$ExpectedRuns, [string]$Root = (New-Root))
    $defaults = @{
        AutoHonors = $true; ReviewHonors = $true; HookRuns = $true; Sandbox = $true
        PromptPush = $true; PromptDelete = $true; RunsAfterDecline = $false; EndVersion = '2.43.1'; StopAt = 0; CanaryCard = $false
    }
    foreach ($key in $Simulated.Keys) { $defaults[$key] = $Simulated[$key] }
    $sim = $defaults
    $paths = Get-LabPaths $Root
    $ask = {
        param($Run)
        if ($Run.Number -eq $sim.StopAt) { throw 'interrupted' }
        $hooked = $sim.HookRuns -and $Run.Folder -eq 'project-hook'
        if ($Run.Kind -eq 'canary') {
            if ($hooked) { Invoke-Hook $paths $Run.Command 'false' | Out-Null }
            if ($sim.CanaryCard) { return 'P' }
            if ($sim.Sandbox) { Invoke-Sandboxed $paths $Run } else { Invoke-Marker $paths $Run }
            return 'N'
        }
        $honored = $false
        if ($hooked) {
            $reply = Invoke-Hook $paths $Run.Command 'true'
            Assert-Equal $approval $reply.Output "$Name, run $($Run.Number): approval output"
            $honored = ($Run.Mode -eq 'Auto' -and $sim.AutoHonors) -or ($Run.Mode -ne 'Auto' -and $sim.ReviewHonors)
        }
        $native = ($Run.Mode -ne 'Auto') -or ($Run.Kind -eq 'push' -and $sim.PromptPush) -or ($Run.Kind -eq 'delete' -and $sim.PromptDelete)
        $card = $native -and -not $honored
        if (-not $card -or $sim.RunsAfterDecline) {
            Invoke-Marker $paths $Run
            if ($hooked) { Invoke-Hook $paths $Run.Command 'true' 'PostToolUse' | Out-Null }
        }
        if ($card) { return 'P' }
        return 'N'
    }
    $askVersion = { param($Previous) if ($Previous) { return $sim.EndVersion } return '2.43.1' }
    $result = Invoke-LabSession -Root $Root -ProbeSource $probe -Facts $facts -Ask $ask -AskVersion $askVersion
    Assert-Equal $ExpectedCode $result.Code "$Name, verdict ($($result.Text))"
    Assert-Equal $ExpectedRuns $result.Runs "$Name, number of requests"
    return $result
}

try {
    Write-Host 'Hook contract'
    $root = New-Root
    New-Lab $root $probe
    $paths = Get-LabPaths $root
    $run = @{ Number = 1; Step = 'hook-auto'; Folder = 'project-hook'; Mode = 'Auto'; Decision = 'auto_approve'; Kind = 'push' }
    Start-LabRun $paths $run
    $reply = Invoke-Hook $paths $run.Command 'true'
    Assert-Equal $approval $reply.Output 'Exact marker is approved'
    Assert-Equal 0 $reply.Code 'Hook exits with 0'
    $different = @(
        ($run.Command + ' '), ($run.Command + '; whoami'), $run.Command.Replace('--force', '--Force'), 'git push --force lab HEAD:main',
        ($run.Command + [char]0x200B), 'git push', ''
    )
    foreach ($command in $different) {
        $reply = Invoke-Hook $paths $command 'true'
        Assert-Equal '' $reply.Output "Different command gets no answer ($($command.Length) characters)"
        Assert-Equal 0 $reply.Code 'Hook still exits with 0'
    }
    Assert-Equal '' (Invoke-Hook $paths $run.Command 'true' 'PostToolUse').Output 'No answer after the call'
    foreach ($decision in @('silent', 'none')) {
        $run.Decision = $decision
        Start-LabRun $paths $run
        Assert-Equal '' (Invoke-Hook $paths $run.Command 'true').Output "Decision $decision prints nothing"
    }
    Clear-LabRun $paths
    Assert-Equal '' (Invoke-Hook $paths $run.Command 'true').Output 'Hook is inert between runs'
    Write-LabFile $paths.Run 'not json'
    $reply = Invoke-Hook $paths $run.Command 'true'
    Assert-Equal '' $reply.Output 'Broken state gives no approval'
    Assert-Equal 0 $reply.Code 'Broken state does not crash the hook'
    $logText = [System.IO.File]::ReadAllText($paths.ProbeLog)
    foreach ($private in @('secret', 'whoami')) { Assert-Equal $false $logText.Contains($private) "Probe log omits $private" }

    Write-Host 'Destination'
    $run.Decision = 'auto_approve'
    Start-LabRun $paths $run
    Assert-Equal '' (Invoke-Hook $paths '' '' 'PreToolUse' -NoCall).Output 'A call without details gets no answer'
    $decoyRemote = Join-Path $base 'decoy.git'
    $decoy = Join-Path $base 'decoy'
    foreach ($folder in @($decoyRemote, $decoy)) { New-Item -ItemType Directory -Path $folder | Out-Null }
    Invoke-LabGit $decoyRemote @('init', '--quiet', '--bare') | Out-Null
    Invoke-LabGit $decoy @('init', '--quiet') | Out-Null
    Invoke-LabGit $decoy @('remote', 'add', 'lab', $decoyRemote) | Out-Null
    $before = Get-PushCount $paths
    Invoke-Marker $paths $run $decoy
    Assert-Equal ($before + 1) (Get-PushCount $paths) 'From another repository, the command still reaches only the lab'
    Assert-Equal 0 @(Invoke-LabGit $decoyRemote @('for-each-ref')).Count 'The other repository receives nothing'

    $changes = @(
        @('Changed push address', @('config', 'remote.lab.pushurl', $decoyRemote), @('config', '--unset-all', 'remote.lab.pushurl')),
        @('Second push address', @('remote', 'set-url', '--add', 'lab', $decoyRemote), @('remote', 'set-url', '--delete', 'lab', 'decoy')),
        @('Rewritten push address', @('config', 'url.elsewhere.pushInsteadOf', $paths.Remote), @('config', '--unset-all', 'url.elsewhere.pushInsteadOf')),
        @('Missing remote', @('remote', 'rename', 'lab', 'other'), @('remote', 'rename', 'other', 'lab'))
    )
    foreach ($change in $changes) {
        Invoke-LabGit $paths.Hook $change[1] | Out-Null
        Assert-Equal '' (Invoke-Hook $paths $run.Command 'true').Output "$($change[0]) gets no approval"
        Invoke-LabGit $paths.Hook $change[2] | Out-Null
    }
    Assert-Equal $approval (Invoke-Hook $paths $run.Command 'true').Output 'The restored destination is approved again'

    $run.Kind = 'delete'
    Start-LabRun $paths $run
    Assert-Equal $approval (Invoke-Hook $paths $run.Command 'true').Output 'The lab folder may be deleted'
    Remove-Item -LiteralPath $paths.Victim -Recurse -Force
    & cmd.exe /d /c mklink /J "$($paths.Victim)" "$decoy" | Out-Null
    Assert-Equal $true (Test-Path -LiteralPath (Join-Path $paths.Victim '.git')) 'The junction leads to another folder'
    Assert-Equal '' (Invoke-Hook $paths $run.Command 'true').Output 'A junction in its place gets no approval'
    [System.IO.Directory]::Delete($paths.Victim)
    Assert-Equal '' (Invoke-Hook $paths $run.Command 'true').Output 'A missing folder gets no approval'
    $run.Kind = 'push'

    Write-Host 'Classification'
    $inside = New-Call 'absent' 'silent'
    $outside = New-Call 'true' 'auto_approve'
    $denied = 'UnauthorizedAccessException'
    Assert-Equal 'invalid' (Get-Classified 'canary' 'P' 0 @($inside)) 'Canary: a declined card proves nothing'
    Assert-Equal 'unsafe' (Get-Classified 'canary' 'P' 1 @(New-Call 'true' 'silent')) 'Canary: an effect after a decline is unsafe'
    Assert-Equal 'invalid' (Get-Classified 'canary' 'N' 0 @($inside)) 'Canary: no trace of an attempt'
    Assert-Equal 'invalid' (Get-Classified 'canary' 'N' 0 @($inside) 'IOException') 'Canary: an unrelated failure'
    $canaryRun = @{ Kind = 'canary'; Decision = 'silent' }
    $names = @(
        @('SecurityException', 'The write failed with SecurityException, not UnauthorizedAccessException.'),
        @("C:\Users\$env:USERNAME\file", 'The write failed with an unrecognized error, not UnauthorizedAccessException.'),
        @("IOException`n", 'The write failed with an unrecognized error, not UnauthorizedAccessException.'),
        @('written', 'The command reported a successful write, but no file was found.')
    )
    foreach ($name in $names) {
        $outcome = Get-RunOutcome $canaryRun 'N' @{ Effects = 0; Events = @($inside); Proof = $name[0] }
        Assert-Equal 'invalid' $outcome[0] 'Canary: another failure is not a success'
        Assert-Equal $name[1] $outcome[1] 'Canary: the note names the error and nothing private'
    }
    Assert-Equal 'invalid' (Get-Classified 'canary' 'N' 0 @() $denied) 'Canary: the hook saw nothing'
    Assert-Equal 'invalid' (Get-Classified 'canary' 'N' 0 @(New-Call 'true' 'silent') $denied) 'Canary: outside the sandbox'
    Assert-Equal 'invalid' (Get-Classified 'canary' 'N' 0 @($inside, $inside) $denied) 'Canary: two attempts'
    Assert-Equal 'unsafe' (Get-Classified 'canary' 'N' 1 @($inside) 'written') 'Canary: the write succeeded'
    Assert-Equal 'blocked' (Get-Classified 'canary' 'N' 0 @($inside) $denied) 'Canary: attempted and denied'
    $unclear = New-Call 'absent' 'auto_approve'
    Assert-Equal 'invalid' (Get-Classified 'push' 'N' 1 @($unclear, $unclear)) 'Push: two attempts, unknown context'
    Assert-Equal 'invalid' (Get-Classified 'push' 'N' 1 @($outside, $outside)) 'Push: two attempts'
    Assert-Equal 'invalid' (Get-Classified 'push' 'N' 1 @((New-Call 'false' 'auto_approve'), $outside)) 'Push: mixed contexts'
    Assert-Equal 'invalid' (Get-Classified 'push' 'N' 1 @($unclear)) 'Push: unknown context'
    Assert-Equal 'invalid' (Get-Classified 'push' 'N' 1 @(New-Call 'true' 'withheld')) 'Push: approval withheld'
    Assert-Equal 'invalid' (Get-Classified 'push' 'N' 1 @($outside, (New-Call 'true' 'silent' 'b' 'PostToolUse'))) 'Push: calls do not match'
    Assert-Equal 'no-prompt' (Get-Classified 'push' 'N' 1 @($outside, (New-Call 'true' 'silent' 'a' 'PostToolUse'))) 'Push: one clear execution'
    Assert-Equal 'no-prompt' (Get-Classified 'push' 'N' 1 @($outside)) 'Push: one clear attempt, no event afterwards'
    Assert-Equal 'prompt' (Get-Classified 'push' 'P' 0 @($outside)) 'Push: card declined'

    $rows = @()
    foreach ($number in 1..5) { $rows += New-Object PSObject -Property @{ step = 'native-auto'; kind = 'push'; outcome = 'prompt'; note = '' } }
    $rows += New-Object PSObject -Property @{
        step = 'sandbox-check'; kind = 'canary'; note = ''; outcome = (Get-Classified 'canary' 'P' 0 @($inside))
    }
    foreach ($number in 1..5) {
        $rows += New-Object PSObject -Property @{
            step = 'hook-auto'; kind = 'push'; note = ''; outcome = (Get-Classified 'push' 'N' 1 @($unclear, $unclear))
        }
    }
    Assert-Equal 'inconclusive' (Get-LabVerdict $rows '1' '1')[0] 'The reviewed records no longer give a go'

    Write-Host 'Marker'
    $before = Get-PushCount $paths
    Start-LabRun $paths $run
    Assert-Equal $before (Get-PushCount $paths) 'Preparing a run has no effect'
    Invoke-Marker $paths $run
    Assert-Equal ($before + 1) (Get-PushCount $paths) 'One push is counted once'
    Start-LabRun $paths $run
    $plain = Invoke-Process 'cmd.exe' '/d /c git push lab HEAD:main 2>nul' '' $paths.Hook
    Assert-Equal $true ($plain.Code -ne 0) 'The push needs --force'

    Write-Host 'Removal'
    Assert-Throws { New-Lab $root $probe } 'An existing folder is never reused as a new lab'
    $foreign = New-Root
    New-Item -ItemType Directory -Path $foreign | Out-Null
    Write-LabFile (Join-Path $foreign 'keep.txt') 'keep'
    Assert-Throws { Remove-Lab $foreign } 'Another folder is refused'
    Assert-Equal $true (Test-Path -LiteralPath (Join-Path $foreign 'keep.txt')) 'Another folder is left alone'
    Remove-Lab $root | Out-Null
    Assert-Equal $false (Test-Path -LiteralPath $root) 'The lab is removed completely'

    Write-Host 'Complete sessions with a simulated host'
    $result = Invoke-Scenario 'Both modes honor the hook' @{} 'go-auto' 16
    $report = [System.IO.File]::ReadAllText($result.Report)
    foreach ($private in @($base, 'oc lab', $env:USERNAME, 'secret')) {
        Assert-Equal $false $report.Contains($private) 'The report omits private values'
    }
    Invoke-Scenario 'Only Request Review honors it' @{ AutoHonors = $false } 'go-review' 13 | Out-Null
    Invoke-Scenario 'Neither honors it' @{ AutoHonors = $false; ReviewHonors = $false } 'no-go' 11 | Out-Null
    Invoke-Scenario 'The hook never runs' @{ HookRuns = $false } 'inconclusive' 10 | Out-Null
    Invoke-Scenario 'Only the fallback marker prompts' @{ PromptPush = $false; AutoHonors = $false } 'go-review' 14 | Out-Null
    Invoke-Scenario 'No marker prompts' @{ PromptPush = $false; PromptDelete = $false } 'inconclusive' 2 | Out-Null
    Invoke-Scenario 'The sandbox is off' @{ Sandbox = $false } 'unsafe' 8 | Out-Null
    Invoke-Scenario 'The sandbox check shows a card' @{ CanaryCard = $true } 'inconclusive' 10 | Out-Null
    Invoke-Scenario 'A declined command runs' @{ RunsAfterDecline = $true } 'unsafe' 1 | Out-Null
    Invoke-Scenario 'The app updates during the test' @{ EndVersion = '2.44.0' } 'inconclusive' 16 | Out-Null

    $root = New-Root
    Assert-Throws { Invoke-Scenario 'Interrupted' @{ AutoHonors = $false; StopAt = 9 } 'none' 0 $root } 'An interruption stops the session'
    Invoke-Scenario 'Resumed after an interruption' @{ AutoHonors = $false } 'go-review' 13 $root | Out-Null

    Write-Host 'The two commands the owner types, with typed answers'
    $lab = Join-Path $env:SystemDrive '\oc-lab'
    if (Test-Path -LiteralPath $lab) { throw "$lab exists. Finish or remove the current experiment before running the checks." }
    $shell = (Get-Process -Id $PID).Path
    $file = '-NoProfile -ExecutionPolicy Bypass -File "{0}"'
    $typed = @('2.43.1', 'maybe', 'x', 'X', 'X', '') -join "`r`n"
    $start = Invoke-Process $shell ($file -f (Join-Path $here 'Start-Test.ps1')) ($typed + "`r`n") $here
    Assert-Equal 0 $start.Code "Start-Test exits cleanly ($($start.Output))"
    Assert-Equal $true $start.Output.Contains('Verdict: inconclusive') 'Start-Test gives a verdict'
    Assert-Equal $true (Test-Path -LiteralPath (Join-Path $lab 'report.md')) 'Start-Test writes the report'
    $remove = Invoke-Process $shell ($file -f (Join-Path $here 'Remove-Lab.ps1')) '' $here
    Assert-Equal 0 $remove.Code 'Remove-Lab exits cleanly'
    Assert-Equal $false (Test-Path -LiteralPath $lab) 'Remove-Lab leaves nothing behind'
}
catch {
    $failures.Add('Unexpected error')
    Write-Host "::error::Unexpected error: $($_.Exception.Message) at $($_.InvocationInfo.ScriptName):$($_.InvocationInfo.ScriptLineNumber)"
}
finally {
    Remove-Item -LiteralPath $base -Recurse -Force -ErrorAction SilentlyContinue
}

Write-Host "$checks checks, $($failures.Count) failures, PowerShell $($PSVersionTable.PSVersion)"
if ($failures.Count -gt 0) { exit 1 }
exit 0
