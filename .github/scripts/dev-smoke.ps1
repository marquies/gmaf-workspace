# Smoke test for `mise run dev` on Windows:
#   1. start it in its own console window
#   2. wait for GMAF-UI (REST + SOAP) and the web UI to listen; web UI answers HTTP
#   3. a second `mise run dev` must refuse because the ports are taken
# Ctrl-C shutdown is NOT tested here: GitHub's Windows runner ignores injected
# console Ctrl-C events even for `ping -t`, so that needs a manual check.
$ErrorActionPreference = 'Stop'
$ports = [ordered]@{ 'REST' = 8242; 'SOAP' = 8481; 'web UI' = 3000 }
$log = Join-Path $PWD 'dev.log'
$failures = @()

function Test-Port([int]$port) {
    $client = [System.Net.Sockets.TcpClient]::new()
    try { return $client.ConnectAsync('127.0.0.1', $port).Wait(1000) } catch { return $false } finally { $client.Dispose() }
}

$runner = Join-Path $PWD 'dev-run.cmd'
Set-Content -Path $runner -Encoding ascii -Value "@mise run dev > `"$log`" 2>&1"
$dev = Start-Process -FilePath cmd.exe -ArgumentList '/c', "`"$runner`"" -PassThru -WindowStyle Minimized
Write-Host "started mise run dev in console pid $($dev.Id)"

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

    $second = & cmd.exe /c 'mise run dev 2>&1'
    $secondCode = $LASTEXITCODE
    Write-Host "second instance (exit $secondCode):"; $second | ForEach-Object { Write-Host "  $_" }
    if ($secondCode -eq 0 -or -not ($second -match 'already in use')) {
        $failures += 'a second mise run dev did not refuse with "port ... already in use"'
    }
}

& taskkill /F /T /PID $dev.Id *> $null
Get-CimInstance Win32_Process |
    Where-Object { $_.CommandLine -match 'gmaf-ui-.*executable\.jar|react-scripts' } |
    ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }

Write-Host "`n===== dev.log (last 40 lines) ====="
if (Test-Path $log) { Get-Content $log | Select-Object -Last 40 | ForEach-Object { Write-Host $_ } }

if ($failures.Count -gt 0) { $failures | ForEach-Object { Write-Host "::error::$_" }; exit 1 }
Write-Host "`nmise run dev: started and refused a second copy"
