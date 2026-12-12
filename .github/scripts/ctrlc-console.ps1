# Root of a test console: re-enables Ctrl-C (the runner starts everything with
# it ignored, and that is inherited), runs the given .cmd as a direct child so
# the child inherits normal Ctrl-C handling, then ignores Ctrl-C for itself only
# and waits, exiting with the child's code.
param([Parameter(Mandatory)] [string]$CmdFile)
Add-Type -Namespace W -Name Ctl -MemberDefinition '[DllImport("kernel32.dll")] public static extern bool SetConsoleCtrlHandler(System.IntPtr h, bool add);'
[W.Ctl]::SetConsoleCtrlHandler([System.IntPtr]::Zero, $false) | Out-Null
$child = Start-Process cmd.exe -ArgumentList '/c', "`"$CmdFile`"" -NoNewWindow -PassThru
[W.Ctl]::SetConsoleCtrlHandler([System.IntPtr]::Zero, $true) | Out-Null
$child.WaitForExit()
exit $child.ExitCode
