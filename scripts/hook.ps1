# Called by each agent's hooks. Reads the event from stdin, starts the sign, returns at once.
# It must never block or fail the agent: always prints valid JSON and exits 0.
param(
    [string]$Agent = 'Your agent',
    [ValidateSet('auto', 'ask', 'done', 'clear')][string]$Kind = 'auto',
    [string]$Message,               # manual use: text under the title
    [switch]$NoStdin,               # manual use: there is no event to read
    [string]$Reply = '{}'           # 'allow' prints the decision Antigravity requires
)
$ErrorActionPreference = 'Stop'
if ($Reply -eq 'allow') { $Reply = '{"decision":"allow"}' }

function Get-Short([string]$text, [int]$max) {
    $t = ($text -replace '[*_`#]', '' -replace '\s+', ' ').Trim()
    if ($t.Length -gt $max) { $t.Substring(0, $max).TrimEnd() + '...' } else { $t }
}

try {
    $e = $null
    if (-not $NoStdin) {
        $reader = New-Object IO.StreamReader ([Console]::OpenStandardInput()), (New-Object Text.UTF8Encoding $false)
        $raw = $reader.ReadToEnd()
        if ($raw.Trim()) { $e = $raw | ConvertFrom-Json }
    }

    $event = [string]$e.hook_event_name
    if (-not $event) { $event = [string]$e.hookEventName }
    $last = [string]$e.last_assistant_message
    if (-not $last) { $last = [string]$e.prompt_response }
    $title = $null

    if ($Kind -eq 'auto') {
        switch -Regex ($event) {
            '^(Stop|AfterAgent)$' { $Kind = 'done' }
            '^(UserPromptSubmit|PostToolUse|BeforeAgent)$' { $Kind = 'clear' }
            '^StopFailure$' { $Kind = 'ask'; $title = "$Agent stopped with an error"; $Message = [string]$e.error }
            default { $Kind = 'ask' }
        }
    }

    # Agents often ask in plain text and then stop. If the reply ends in a question, that is an ask.
    if ($Kind -eq 'done' -and $last) {
        $lastLine = @($last -split "\r?\n" | Where-Object { $_.Trim() })[-1]
        if ($lastLine -match '[?؟？][\s*_`"'')\]]*$') { $Kind = 'ask'; if (-not $Message) { $Message = $lastLine } }
    }

    if (-not $title) { $title = if ($Kind -eq 'ask') { "$Agent needs your answer" } else { "$Agent is finished" } }

    if (-not $Message -and $Kind -eq 'ask') {
        $toolInput = $e.tool_input
        if (-not $toolInput) { $toolInput = $e.toolCall.args }
        if ($toolInput.questions) { $Message = [string]@($toolInput.questions)[0].question }
        elseif ($e.message) { $Message = [string]$e.message }
        elseif ($e.tool_name) { $Message = "Permission to use $($e.tool_name)" }
    }
    $folder = [string]$e.cwd
    if (-not $folder -and $e.workspacePaths) { $folder = [string]@($e.workspacePaths)[0] }
    $project = if ($folder) { ($folder.TrimEnd('\', '/') -split '[\\/]')[-1] } else { '' }
    $detail = (@((Get-Short $project 60), (Get-Short $Message 160)) | Where-Object { $_ }) -join "`n"

    $session = [string]$e.session_id
    if (-not $session) { $session = [string]$e.conversationId }
    if (-not $session) { $session = 'manual' }
    $dir = Join-Path ([IO.Path]::GetTempPath()) 'AgentAlert'
    [void][IO.Directory]::CreateDirectory($dir)
    $stateFile = Join-Path $dir ((($Agent + '-' + $session) -replace '[^\w-]', '_') + '.state')

    # One permission prompt can raise several events a few seconds apart; show one sign for it.
    $repeat = $false
    if ($Kind -eq 'ask' -and $session -ne 'manual' -and (Test-Path -LiteralPath $stateFile)) {
        $repeat = [IO.File]::ReadAllText($stateFile).StartsWith('ask ') -and
            ([DateTime]::UtcNow - [IO.File]::GetLastWriteTimeUtc($stateFile)).TotalSeconds -lt 8
    }

    if (-not $repeat) {
        $id = [Guid]::NewGuid().ToString('N')
        [IO.File]::WriteAllText($stateFile, "$Kind $id")      # closes this session's older sign
        if ($Kind -ne 'clear') {
            $payloadPath = Join-Path $dir "$id.json"
            $json = @{ title = $title; detail = $detail; stateFile = $stateFile; id = $id } | ConvertTo-Json -Compress
            [IO.File]::WriteAllText($payloadPath, $json, (New-Object Text.UTF8Encoding $false))
            $overlay = Join-Path $PSScriptRoot 'overlay.ps1'
            Start-Process powershell.exe -WindowStyle Hidden -ArgumentList "-NoProfile -STA -ExecutionPolicy Bypass -File `"$overlay`" -Kind $Kind -PayloadPath `"$payloadPath`""
        }
    }
} catch {
    try { [IO.File]::AppendAllText((Join-Path ([IO.Path]::GetTempPath()) 'AgentAlert-error.log'), "$(Get-Date -Format s) $Agent $(([string]$_ -split ': {')[0])`r`n") } catch { }
}
if (-not $NoStdin) { [Console]::Out.Write($Reply) }
exit 0
