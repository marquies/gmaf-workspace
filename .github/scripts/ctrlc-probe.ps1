# Diagnostic: which layer of `mise run <task>` -> cmd -> bash.cmd -> bash -> native
# child reacts to a console Ctrl-C on Windows? Each case runs in its own console,
# gets one CTRL_C_EVENT after a few seconds, and reports whether it ended and
# what it printed. Informational only.
$ErrorActionPreference = 'Stop'
# The runner starts jobs with Ctrl-C ignored, and that setting is inherited, so
# even `ping -t` would shrug off the event. Restore normal Ctrl-C processing
# here so the consoles started below behave like a student's terminal.
Add-Type -Namespace W -Name Ctl -MemberDefinition '[DllImport("kernel32.dll")] public static extern bool SetConsoleCtrlHandler(System.IntPtr h, bool add);'
[W.Ctl]::SetConsoleCtrlHandler([System.IntPtr]::Zero, $false) | Out-Null
$work = Join-Path $PWD 'ctrlc-probe'
$console = Join-Path $PSScriptRoot 'ctrlc-console.ps1'
New-Item -ItemType Directory -Force $work | Out-Null

# Probe tasks, loaded by mise automatically next to mise.toml.
Set-Content -Encoding ascii -Path 'mise.local.toml' -Value @'
[tasks.probe-bash]
run_windows = "scripts\\bash.cmd -c \"trap 'echo TRAP-INT; exit 0' INT; echo READY; while :; do sleep 1; done\""
run = "true"
[tasks.probe-bash-m]
run_windows = "scripts\\bash.cmd -c \"set -m; trap 'echo TRAP-INT; exit 0' INT; ping -t 127.0.0.1 >/dev/null & echo READY; while :; do sleep 1; done\""
run = "true"
[tasks.probe-native]
run_windows = "ping -t 127.0.0.1"
run = "true"
'@

$cases = [ordered]@{
    'A mise -> bash trap'               = 'mise run probe-bash'
    'B bash.cmd -> bash trap (no mise)' = "scripts\bash.cmd -c `"trap 'echo TRAP-INT; exit 0' INT; echo READY; while :; do sleep 1; done`""
    'C mise -> native ping'             = 'mise run probe-native'
    'D mise -> bash set -m + bg ping'   = 'mise run probe-bash-m'
    'E bash set -m + bg ping (no mise)' = "scripts\bash.cmd -c `"set -m; trap 'echo TRAP-INT; exit 0' INT; ping -t 127.0.0.1 >/dev/null & echo READY; while :; do sleep 1; done`""
}

function Send-CtrlC([int]$consolePid) {
    $code = @"
Add-Type -Namespace W -Name K -MemberDefinition '
[DllImport("kernel32.dll")] public static extern bool FreeConsole();
[DllImport("kernel32.dll")] public static extern bool AttachConsole(uint p);
[DllImport("kernel32.dll")] public static extern bool SetConsoleCtrlHandler(System.IntPtr h, bool add);
[DllImport("kernel32.dll")] public static extern bool GenerateConsoleCtrlEvent(uint e, uint g);'
[W.K]::FreeConsole() | Out-Null
if (-not [W.K]::AttachConsole($consolePid)) { exit 2 }
[W.K]::SetConsoleCtrlHandler([System.IntPtr]::Zero, `$true) | Out-Null
if (-not [W.K]::GenerateConsoleCtrlEvent(0, 0)) { exit 3 }
Start-Sleep -Seconds 1
"@
    (Start-Process powershell -ArgumentList '-NoProfile', '-Command', $code -PassThru -Wait -WindowStyle Hidden).ExitCode
}

function Get-Tree([int]$root) {
    $all = Get-CimInstance Win32_Process
    $ids = @($root); $found = @()
    while ($ids.Count) {
        $kids = @($all | Where-Object { $ids -contains $_.ParentProcessId })
        $found += $kids; $ids = @($kids | ForEach-Object ProcessId)
    }
    $found
}

$i = 0
foreach ($name in $cases.Keys) {
    $i++
    $log = Join-Path $work "case$i.log"
    $cmdFile = Join-Path $work "case$i.cmd"
    Set-Content -Encoding ascii -Path $cmdFile -Value "@$($cases[$name]) > `"$log`" 2>&1"
    $p = Start-Process powershell -ArgumentList '-NoProfile', '-File', $console, $cmdFile -PassThru -WindowStyle Minimized
    Start-Sleep -Seconds 8
    $tree = @(Get-Tree $p.Id)
    $before = @($tree | ForEach-Object { "$($_.Name)#$($_.ProcessId)" }) -join ' '
    $sent = Send-CtrlC $p.Id
    $ended = $p.WaitForExit(15000)
    Start-Sleep -Seconds 2
    # by PID, since orphans no longer hang off the console process
    $left = @($tree | Where-Object { Get-Process -Id $_.ProcessId -ErrorAction SilentlyContinue })
    Write-Host "===== $name"
    Write-Host "  tree before : $before"
    Write-Host "  ctrl-c sent : helper exit $sent"
    Write-Host "  console proc: $(if ($ended) { "exited ($($p.ExitCode))" } else { 'STILL RUNNING after 15s' })"
    Write-Host "  left behind : $(@($left | ForEach-Object { "$($_.Name)#$($_.ProcessId)" }) -join ' ')"
    Write-Host "  output      :"
    if (Test-Path $log) { Get-Content $log | Select-Object -Last 8 | ForEach-Object { Write-Host "    $_" } }
    # clean up whatever survived before the next case
    if (-not $ended) { & taskkill /F /T /PID $p.Id *> $null }
    $left | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
}
Remove-Item mise.local.toml
