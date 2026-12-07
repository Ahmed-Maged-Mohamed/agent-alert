# Installs Agent Alert for every supported agent found on this PC.
#   install.ps1              install or update
#   install.ps1 -Uninstall   remove the hooks and the program
# Existing settings are kept; each changed file gets a .agent-alert-backup copy first.
param(
    [switch]$Uninstall,
    [string]$UserDir = $env:USERPROFILE,
    [string]$InstallDir = (Join-Path $env:LOCALAPPDATA 'AgentAlert')
)
$ErrorActionPreference = 'Stop'
$hookPath = (Join-Path $InstallDir 'hook.ps1') -replace '\\', '/'
$marker = '*AgentAlert*hook.ps1*'

function Get-Command-Line([string]$agent, [string]$extra) {
    ("powershell.exe -NoProfile -ExecutionPolicy Bypass -File `"$hookPath`" -Agent $agent $extra").Trim()
}
function New-Handler([string]$agent, [int]$timeout, [string]$extra) {
    [pscustomobject]@{ type = 'command'; command = (Get-Command-Line $agent $extra); timeout = $timeout }
}
function New-Group($handler, [string]$matcher) {
    $g = [ordered]@{}
    if ($matcher) { $g.matcher = $matcher }
    $g.hooks = @($handler)
    [pscustomobject]$g
}
function Read-Settings([string]$path) {
    if (Test-Path -LiteralPath $path) {
        $text = [IO.File]::ReadAllText($path)
        if ($text.Trim()) { return ($text | ConvertFrom-Json) }   # invalid JSON stops here, file untouched
    }
    [pscustomobject]@{}
}
function Save-Settings([string]$path, $value) {
    [void][IO.Directory]::CreateDirectory((Split-Path $path))
    if (Test-Path -LiteralPath $path) { Copy-Item -LiteralPath $path "$path.agent-alert-backup" -Force }
    [IO.File]::WriteAllText($path, ($value | ConvertTo-Json -Depth 50), (New-Object Text.UTF8Encoding $false))
}
function Set-Prop($obj, [string]$name, $value) { $obj | Add-Member -NotePropertyName $name -NotePropertyValue $value -Force }

# Claude, Codex and Gemini CLI share one layout: hooks -> event -> groups -> handlers.
function Update-HookFile([string]$path, $events) {
    if ($Uninstall -and -not (Test-Path -LiteralPath $path)) { return }
    $s = Read-Settings $path
    if (-not $s.hooks) { Set-Prop $s 'hooks' ([pscustomobject]@{}) }
    foreach ($p in @($s.hooks.PSObject.Properties)) {          # drop our old entries only
        $groups = @(foreach ($g in @($p.Value)) {
            $keep = @($g.hooks | Where-Object { $_.command -notlike $marker })
            if ($keep.Count) { $g.hooks = $keep; $g }
        })
        if ($groups.Count) { $p.Value = $groups } else { $s.hooks.PSObject.Properties.Remove($p.Name) }
    }
    if (-not $Uninstall) {
        foreach ($name in $events.Keys) {
            $existing = @($s.hooks.$name | Where-Object { $_ })
            Set-Prop $s.hooks $name @($existing + @($events[$name]))
        }
    }
    if (-not @($s.hooks.PSObject.Properties).Count) { $s.PSObject.Properties.Remove('hooks') }
    Save-Settings $path $s
}

if (-not $Uninstall) {
    [void][IO.Directory]::CreateDirectory($InstallDir)
    foreach ($f in 'hook.ps1', 'overlay.ps1', 'agent-alert.cmd') { Copy-Item (Join-Path $PSScriptRoot $f) $InstallDir -Force }
    if (-not (Test-Path (Join-Path $InstallDir 'config.json'))) { Copy-Item (Join-Path $PSScriptRoot 'config.json') $InstallDir }
}
$verb = if ($Uninstall) { 'Removed from' } else { 'Connected' }

if (Test-Path (Join-Path $UserDir '.claude')) {
    $h = New-Handler 'Claude' 15
    Update-HookFile (Join-Path $UserDir '.claude\settings.json') ([ordered]@{
        PreToolUse        = New-Group $h 'AskUserQuestion'
        PermissionRequest = New-Group $h
        Notification      = New-Group $h 'permission_prompt|elicitation_dialog|elicitation_url_dialog|agent_needs_input'
        PostToolUse       = New-Group $h 'AskUserQuestion'
        UserPromptSubmit  = New-Group $h
        Stop              = New-Group $h
        StopFailure       = New-Group $h
    })
    "$verb Claude Code"
}

if (Test-Path (Join-Path $UserDir '.codex')) {
    $h = New-Handler 'Codex' 15
    Update-HookFile (Join-Path $UserDir '.codex\hooks.json') ([ordered]@{
        PreToolUse        = New-Group $h '^request_user_input$'
        PermissionRequest = New-Group $h
        UserPromptSubmit  = New-Group $h
        Stop              = New-Group $h
    })
    "$verb Codex"
    if (-not $Uninstall) { '  -> Codex skips new hooks until you trust them: run /hooks in Codex and approve Agent Alert.' }
}

# Antigravity: ~/.gemini/config/hooks.json, hook name -> event; Stop takes a flat handler list.
if ((Test-Path (Join-Path $UserDir '.gemini\antigravity')) -or (Test-Path (Join-Path $UserDir '.gemini\config'))) {
    $path = Join-Path $UserDir '.gemini\config\hooks.json'
    if (-not $Uninstall -or (Test-Path -LiteralPath $path)) {
        $s = Read-Settings $path
        $s.PSObject.Properties.Remove('agent-alert')
        if (-not $Uninstall) {
            Set-Prop $s 'agent-alert' ([pscustomobject][ordered]@{
                PreToolUse  = @(New-Group (New-Handler 'Antigravity' 15 '-Kind ask -Reply allow') 'ask_question')
                PostToolUse = @(New-Group (New-Handler 'Antigravity' 15 '-Kind clear') 'ask_question')
                Stop        = @(New-Handler 'Antigravity' 15 '-Kind done')
            })
        }
        Save-Settings $path $s
        "$verb Antigravity"
    }
}

# The older Gemini CLI (timeouts are milliseconds there).
if ((Test-Path (Join-Path $UserDir '.gemini\settings.json')) -or (Get-Command gemini -ErrorAction SilentlyContinue)) {
    $h = New-Handler 'Gemini' 15000
    Update-HookFile (Join-Path $UserDir '.gemini\settings.json') ([ordered]@{
        Notification = New-Group $h
        BeforeTool   = New-Group $h 'ask_user'
        BeforeAgent  = New-Group $h
        AfterAgent   = New-Group $h
    })
    "$verb Gemini CLI"
}

if ($Uninstall) {
    foreach ($f in 'hook.ps1', 'overlay.ps1', 'agent-alert.cmd', 'config.json') {
        $p = Join-Path $InstallDir $f
        if (Test-Path -LiteralPath $p) { Remove-Item -LiteralPath $p -Force }
    }
    'Agent Alert is uninstalled.'
} else { "Installed in $InstallDir. Restart any agent that is already open." }
