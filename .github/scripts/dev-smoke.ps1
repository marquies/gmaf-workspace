# Smoke test for `mise run dev` on Windows, the way a student runs it:
#   1. start it in its own console window
#   2. wait for GMAF-UI (REST + SOAP) and the web UI to listen
#   3. a second `mise run dev` must refuse because the ports are taken
#   4. press Ctrl-C in that console, i.e. send it a real CTRL_C_EVENT
#   5. nothing may keep running or keep listening afterwards
$ErrorActionPreference = 'Stop'
# The runner starts jobs with Ctrl-C ignored, and that setting is inherited, so
# even `ping -t` would shrug off the event. Restore normal Ctrl-C processing
# here so the consoles started below behave like a student's terminal.
Add-Type -Namespace W -Name Ctl -MemberDefinition '[DllImport("kernel32.dll")] public static extern bool SetConsoleCtrlHandler(System.IntPtr h, bool add);'
[W.Ctl]::SetConsoleCtrlHandler([System.IntPtr]::Zero, $false) | Out-Null
$ports = @{ 'REST' = 8242; 'SOAP' = 8481; 'web UI' = 3000 }
$log = Join-Path $PWD 'dev.log'
$failures = @()

function Test-Port([int]$port) {
    $client = [System.Net.Sockets.TcpClient]::new()
    try { return $client.ConnectAsync('127.0.0.1', $port).Wait(1000) } catch { return $false } finally { $client.Dispose() }
}

function Get-DevProcesses {
    Get-CimInstance Win32_Process |
        Where-Object { $_.CommandLine -match 'gmaf-ui-.*executable\.jar|react-scripts|webpack' } |
        Select-Object ProcessId, Name, CommandLine
}

# Start-Process gives cmd.exe a console of its own, like a terminal window.
$runner = Join-Path $PWD 'dev-run.cmd'
Set-Content -Path $runner -Encoding ascii -Value "@mise run dev > `"$log`" 2>&1"
$dev = Start-Process powershell -ArgumentList '-NoProfile', '-File', (Join-Path $PSScriptRoot 'ctrlc-console.ps1'), $runner -PassThru -WindowStyle Minimized
Write-Host "started mise run dev in console pid $($dev.Id)"

# ---- 2. wait for every port ------------------------------------------------
$deadline = (Get-Date).AddMinutes(6)
$pending = @($ports.Keys)
while ($pending.Count -gt 0 -and (Get-Date) -lt $deadline -and -not $dev.HasExited) {
    $pending = @($pending | Where-Object { -not (Test-Port $ports[$_]) })
    if ($pending.Count -gt 0) { Start-Sleep -Seconds 3 }
}
if ($dev.HasExited) { $failures += "mise run dev exited early (code $($dev.ExitCode))" }
foreach ($name in $pending) { $failures += "$name port $($ports[$name]) never started listening" }

if ($failures.Count -eq 0) {
    Write-Host 'all ports listening'
    try {
        $web = Invoke-WebRequest -UseBasicParsing -TimeoutSec 30 "http://localhost:$($ports['web UI'])/"
        Write-Host "web UI answered HTTP $($web.StatusCode)"
    } catch { $failures += "web UI did not answer HTTP: $_" }

    # ---- 3. second instance must refuse -----------------------------------
    $second = & cmd.exe /c 'mise run dev 2>&1'
    $secondCode = $LASTEXITCODE
    Write-Host "second instance (exit $secondCode):"; $second | ForEach-Object { Write-Host "  $_" }
    if ($secondCode -eq 0 -or -not ($second -match 'already in use')) {
        $failures += 'a second mise run dev did not refuse with "port ... already in use"'
    }
}

# ---- 4. Ctrl-C ------------------------------------------------------------
# A process can only signal the console it is attached to, so a throwaway
# PowerShell detaches from ours, attaches to the dev console and fires the event.
$ctrlC = @"
Add-Type -Namespace W -Name K -MemberDefinition '
[DllImport("kernel32.dll")] public static extern bool FreeConsole();
[DllImport("kernel32.dll")] public static extern bool AttachConsole(uint p);
[DllImport("kernel32.dll")] public static extern bool SetConsoleCtrlHandler(System.IntPtr h, bool add);
[DllImport("kernel32.dll")] public static extern bool GenerateConsoleCtrlEvent(uint e, uint g);'
[W.K]::FreeConsole() | Out-Null
if (-not [W.K]::AttachConsole($($dev.Id))) { exit 2 }
[W.K]::SetConsoleCtrlHandler([System.IntPtr]::Zero, `$true) | Out-Null
if (-not [W.K]::GenerateConsoleCtrlEvent(0, 0)) { exit 3 }
Start-Sleep -Seconds 2
"@
if (-not $dev.HasExited) {
    $helper = Start-Process powershell -ArgumentList '-NoProfile', '-Command', $ctrlC -PassThru -Wait -WindowStyle Hidden
    Write-Host "sent Ctrl-C (helper exit $($helper.ExitCode))"
    if ($helper.ExitCode -ne 0) { $failures += "could not deliver Ctrl-C (helper exit $($helper.ExitCode))" }
    if (-not $dev.WaitForExit(60000)) { $failures += 'mise run dev still running 60s after Ctrl-C' }
    else { Write-Host "mise run dev exited with code $($dev.ExitCode)" }
}

# ---- 5. nothing left behind -----------------------------------------------
Start-Sleep -Seconds 5
foreach ($name in $ports.Keys) {
    if (Test-Port $ports[$name]) { $failures += "$name port $($ports[$name]) still listening after Ctrl-C" }
}
$left = @(Get-DevProcesses)
if ($left.Count -gt 0) {
    $failures += "processes left running after Ctrl-C: $(($left | ForEach-Object { "$($_.Name)#$($_.ProcessId)" }) -join ', ')"
    $left | Format-Table -AutoSize -Wrap | Out-String | Write-Host
}

Write-Host "`n===== dev.log ====="
if (Test-Path $log) { Get-Content $log | Select-Object -Last 120 | ForEach-Object { Write-Host $_ } }

if ($failures.Count -gt 0) {
    $failures | ForEach-Object { Write-Host "::error::$_" }
    $left | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
    exit 1
}
Write-Host "`nmise run dev: started, refused a second copy, stopped cleanly on Ctrl-C"
