# Agent Alert

Full-screen signs for AI coding agents on Windows:

- **Red warning triangle**: the agent has a question, needs permission, or stopped with an error. Stays until you click it.
- **Red bell**: the agent finished. Closes after 15 seconds or on a click.

Works with Claude Code, Codex, Antigravity and the older Gemini CLI. The signs never take keyboard focus.

| Needs your answer | Finished |
|---|---|
| ![Red warning triangle](images/needs-answer.png) | ![Red bell](images/finished.png) |

## Install

**Without an agent:** on GitHub choose Code, then Download ZIP. Extract it, then double-click `Install.cmd`. If Windows shows a blue warning, choose More info, then Run anyway.

**With an agent:** clone or copy this folder, named `agent-alert`, into the agent's skills folder, then say "install agent alert".

- Claude Code: `%USERPROFILE%\.claude\skills\`
- Codex: `%USERPROFILE%\.agents\skills\`

Then restart any open agents. In Codex, also run `/hooks` once and approve Agent Alert.

The installer keeps your existing settings and saves a `.agent-alert-backup` copy of each file it changes. To remove it, double-click `Uninstall.cmd`.

## Good to know

- Antigravity shows no sign for permission prompts, because it has no hook for them.
- For Claude, Codex and Gemini CLI, a final reply ending in a question mark shows the triangle instead of the bell.
- Timing and sound: `%LOCALAPPDATA%\AgentAlert\config.json` (0 seconds = stay until clicked).
- Errors are logged to `%TEMP%\AgentAlert-error.log`.

## Any other agent or script

    "%LOCALAPPDATA%\AgentAlert\agent-alert.cmd" ask "Aider" "Which database?"
    "%LOCALAPPDATA%\AgentAlert\agent-alert.cmd" done "Aider"
