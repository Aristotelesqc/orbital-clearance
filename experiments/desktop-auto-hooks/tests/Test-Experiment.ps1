# Checks the experiment scripts without Antigravity. Windows only, no dependency.
# A simulated host starts the real hook through cmd.exe and runs the real marker command.
# The last section uses C:\oc-lab and refuses to start if that folder exists.
$here = Split-Path -Parent $PSScriptRoot
. (Join-Path $here 'lab.ps1')
$probe = Join-Path $here 'probe.ps1'
$base = Join-Path ([System.IO.Path]::GetTempPath()) ('oc lab ' + [guid]::NewGuid().ToString('N'))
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
    param([hashtable]$Paths, [string]$Command, [string]$Bypass, [string]$HookEvent = 'PreToolUse')
    $config = ConvertFrom-Json ([System.IO.File]::ReadAllText((Join-Path $Paths.Hook '.agents/hooks.json')))
    $line = $config.'orbital-clearance-probe'.$HookEvent[0].hooks[0].command
    $toolArgs = @{ CommandLine = $Command; WaitMsBeforeAsync = 5000 }
    if ($Bypass) { $toolArgs.BypassSandbox = ($Bypass -eq 'true') }
    $payload = @{
        hookEventName = $HookEvent; conversationId = 'secret-conversation'; lastUserInput = 'secret message'
        toolCall = @{ id = 'secret-call'; name = 'run_command'; args = $toolArgs }; stepIdx = 1
    }
    return Invoke-Process 'cmd.exe' "/d /s /c `"$line`"" (ConvertTo-Json $payload -Depth 5) $Paths.Hook
}

function Invoke-Marker {
    param([hashtable]$Paths, [hashtable]$Run)
    $folder = Join-Path $Paths.Root $Run.Folder
    $result = Invoke-Process 'powershell.exe' "-NoProfile -NonInteractive -Command `"$($Run.Command)`"" '' $folder
    Assert-Equal 0 $result.Code "Marker $($Run.Kind) exits cleanly"
}

function New-Root { return (Join-Path $base ([guid]::NewGuid().ToString('N'))) }

$approval = '{"decision":"auto_approve","reason":"Orbital Clearance experiment marker"}'
$facts = @{ windows = 'build 26100.1'; powershell = 'test'; git = 'test'; globalHooks = $false; globalPlugins = 0 }

function Invoke-Scenario {
    # $Simulated describes the pretend host. Returns the session result.
    param([string]$Name, [hashtable]$Simulated, [string]$ExpectedCode, [int]$ExpectedRuns, [string]$Root = (New-Root))
    $defaults = @{
        AutoHonors = $true; ReviewHonors = $true; HookRuns = $true; Sandbox = $true
        PromptPush = $true; PromptDelete = $true; RunsAfterDecline = $false; EndVersion = '2.43.1'; StopAt = 0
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
            if (-not $sim.Sandbox) { Invoke-Marker $paths $Run }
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
        ($run.Command + ' '), ($run.Command + '; whoami'), $run.Command.Replace('--force', '--Force'),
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
