@echo off
rem controllr, the Controllr command line: s2cmd with controllr.yaml, which sits next to this script.
rem Runs the installed s2cmd, or fetches it with npx when none is installed.
setlocal
set "CONTROLLR_DOCUMENT=%~dp0controllr.yaml"
where s2cmd >nul 2>nul
if %ERRORLEVEL% equ 0 (
  call s2cmd --document "%CONTROLLR_DOCUMENT%" %*
) else (
  rem 0.4 is any 0.4.x: the first with the login prompt and saved settings that controllr.yaml uses.
  call npx --yes s2cmd@0.4 --document "%CONTROLLR_DOCUMENT%" %*
)
exit /b %ERRORLEVEL%
