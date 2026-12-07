---
name: agent-alert
description: Installs, tests, configures or removes Agent Alert on Windows - a big full-screen red warning sign when an AI coding agent (Claude Code, Codex, Antigravity, Gemini CLI) needs an answer or permission, and a big red bell when it finishes. Use whenever the user wants to notice that an agent is waiting or done, asks for an on-screen alert, popup, sound or notification for agents, mentions agent-alert, or wants to change how long the signs stay or mute them.
---

# Agent Alert

Windows only: the signs are drawn with Windows PowerShell 5.1, which is built in. Nothing else is needed. On macOS or Linux, say it is not supported instead of trying.

Paths below are relative to this skill's folder. Use absolute paths when you run them.

## Install or update

1. Tell the user it adds hooks to the global settings of each agent it finds (`~/.claude/settings.json`, `~/.codex/hooks.json`, `~/.gemini/config/hooks.json`, `~/.gemini/settings.json`), keeps what is there, and saves a `.agent-alert-backup` copy. If they asked to install it, that is their go-ahead.
2. Run:

       powershell.exe -NoProfile -ExecutionPolicy Bypass -File "<skill folder>/scripts/install.ps1"

   Use the installer instead of editing those files by hand: each agent has a different layout, and it can be rerun safely. If a sandbox blocks writing to the user's home folder, request approval, or ask the user to double-click `Install.cmd`.
3. Show a test sign. Warn the user first, since it covers the screen:

       powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$env:LOCALAPPDATA/AgentAlert/hook.ps1" -NoStdin -Kind done -Agent "Agent Alert" -Message "It works"

   That line is PowerShell; in another shell, write out the LOCALAPPDATA path. Use `-Kind ask` for the warning sign.
4. Report which agents the installer connected, and pass on what the user must do:
   - Restart agents that are already open.
   - Codex: run `/hooks` once and approve Agent Alert. Codex ignores new hooks until then. The user should do this themselves, because it is their trust decision.
   - Antigravity: questions and finishing show a sign, but permission prompts do not, because it has no hook for them.

## Change settings

Edit `%LOCALAPPDATA%\AgentAlert\config.json`. Changes apply to the next sign, and updates keep this file.

- `askSeconds`: how long the warning sign stays; 0 (default) means until clicked
- `doneSeconds`: how long the bell stays; default 15
- `sound`: true or false

## Uninstall

Run `scripts/install.ps1` with `-Uninstall`. It removes only Agent Alert's own hooks.

## If no sign appears

Check `%TEMP%\AgentAlert-error.log`, then show a test sign as above. If the test sign works, the agent is not calling the hook: it needs a restart, or in Codex the hooks are not trusted yet.
