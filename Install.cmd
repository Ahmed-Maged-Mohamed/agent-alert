@echo off
title Agent Alert
if not exist "%~dp0scripts\install.ps1" (
  echo Please extract the whole zip first, then run Install.cmd from the extracted folder.
  pause
  exit /b 1
)
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\install.ps1"
if errorlevel 1 (
  echo.
  echo Install failed. The message above says why.
  pause
  exit /b 1
)
call "%LOCALAPPDATA%\AgentAlert\agent-alert.cmd" done "Agent Alert" "It works. This is the sign you will see when an agent finishes."
echo.
pause
