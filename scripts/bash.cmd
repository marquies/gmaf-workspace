@echo off
rem Windows entry point for the mise tasks: runs a script with Git for Windows' bash.
rem
rem mise runs tasks through `cmd /c` on Windows, so a plain `bash` would be looked
rem up on PATH. Git's installer only puts Git\cmd there (no bash.exe), and with WSL
rem installed C:\Windows\System32\bash.exe wins instead - running the scripts in
rem Linux, where none of the mise-managed tools exist. So find Git's own bash.
setlocal
set "GMAF_BASH="
if defined GMAF_BASH_EXE if exist "%GMAF_BASH_EXE%" set "GMAF_BASH=%GMAF_BASH_EXE%"
if not defined GMAF_BASH for /f "delims=" %%G in ('where git 2^>nul') do if not defined GMAF_BASH call :fromgit "%%G"
if not defined GMAF_BASH if exist "%ProgramFiles%\Git\bin\bash.exe" set "GMAF_BASH=%ProgramFiles%\Git\bin\bash.exe"
if not defined GMAF_BASH if exist "%LOCALAPPDATA%\Programs\Git\bin\bash.exe" set "GMAF_BASH=%LOCALAPPDATA%\Programs\Git\bin\bash.exe"
if not defined GMAF_BASH (
    echo !! Git Bash not found. Install Git for Windows ^(https://git-scm.com/download/win^)
    echo    or set GMAF_BASH_EXE to the full path of its bin\bash.exe.
    exit /b 1
)
"%GMAF_BASH%" %*
exit /b %ERRORLEVEL%

:fromgit
rem git.exe sits in <Git>\cmd or <Git>\mingw64\bin; bash.exe in <Git>\bin.
for %%D in ("%~dp1..") do if exist "%%~fD\bin\bash.exe" set "GMAF_BASH=%%~fD\bin\bash.exe"
if not defined GMAF_BASH for %%D in ("%~dp1..\..") do if exist "%%~fD\bin\bash.exe" set "GMAF_BASH=%%~fD\bin\bash.exe"
exit /b 0
