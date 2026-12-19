@echo off
rem brbos, the BrbOS command line: s2cmd with brbos.yaml, which sits next to this script.
rem Runs the installed s2cmd, or fetches it with npx when none is installed.
setlocal
set "BRBOS_DOCUMENT=%~dp0brbos.yaml"
where s2cmd >nul 2>nul
if %ERRORLEVEL% equ 0 (
  call s2cmd --document "%BRBOS_DOCUMENT%" %*
) else (
  rem 0.4 is any 0.4.x: the first with the login prompt and saved settings that brbos.yaml uses.
  call npx --yes s2cmd@0.4 --document "%BRBOS_DOCUMENT%" %*
)
exit /b %ERRORLEVEL%
