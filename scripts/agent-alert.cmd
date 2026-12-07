@echo off
rem Usage: agent-alert ask^|done^|clear "Agent name" "Optional message"
set "AA_NAME=%~2"
if not defined AA_NAME set "AA_NAME=Your agent"
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0hook.ps1" -NoStdin -Kind %1 -Agent "%AA_NAME%" -Message "%~3"
