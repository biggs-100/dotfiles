# ============================================================
# PowerShell 7 Profile — Catppuccin Mocha + Fish Style
# ============================================================

# --- Starship prompt (Rust binary, ~100ms vs oh-my-posh ~800ms) ---
$env:PATH += ";$env:LOCALAPPDATA\Microsoft\WindowsApps;$env:LOCALAPPDATA\starship"
Invoke-Expression (& starship init powershell)

# --- PSReadLine (always loaded — it's fast) ---
Import-Module PSReadLine

# --- posh-git: lazy completer for git ---
Register-ArgumentCompleter -Native -CommandName git -ScriptBlock {
    param($commandName, $parameterName, $wordToComplete, $commandAst, $cursorPosition)
    if (-not (Get-Module posh-git)) { Import-Module posh-git -ErrorAction SilentlyContinue }
    $cmds = @('add','bisect','branch','checkout','cherry-pick','clean','clone','commit','diff','fetch','grep','init','log','merge','mv','pull','push','rebase','reflog','remote','reset','restore','rm','show','stash','status','submodule','switch','tag','worktree')
    $w = $wordToComplete -replace '^-',''
    $cmds | Where-Object { $_ -like "$w*" } | ForEach-Object {
        [System.Management.Automation.CompletionResult]::new($_, $_, 'ParameterValue', "git $_")
    }
}

# ============================================================
# External tools (guarded: a missing tool never breaks startup)
# ============================================================

# zoxide: fish-style frecency directory jumping (z, zi, z -)
if (Get-Command zoxide -ErrorAction SilentlyContinue) {
    Invoke-Expression (& zoxide init powershell --cmd z | Out-String)
} else {
    # Fallback: ZLocation, loaded lazily on first 'z'
    function z {
        Import-Module ZLocation
        z @args
    }
}

# eza: modern ls (icons, git status, colors) in a real terminal;
# Terminal-Icons fallback when output is redirected or eza is missing.
$script:HasEza = (-not [Console]::IsOutputRedirected) -and [bool](Get-Command eza -ErrorAction SilentlyContinue)
function Enable-TerminalIcons {
    if (-not (Get-Module Terminal-Icons)) { Import-Module Terminal-Icons }
}
# Remove the built-in ls alias so our wrapper function wins.
Remove-Item -Path Alias:ls -ErrorAction SilentlyContinue
if ($script:HasEza) {
    function ls { eza --icons --group-directories-first @args }
    function ll { eza -l --git --icons --group-directories-first @args }
    function la { eza -la --git --icons --group-directories-first @args }
} else {
    function ls { Enable-TerminalIcons; Get-ChildItem @args }
    function ll { Enable-TerminalIcons; Get-ChildItem @args }
    function la { Enable-TerminalIcons; Get-ChildItem -Force @args }
}

# fzf: fuzzy history / file / directory pickers (fish-style ctrl-r pager)
if (Get-Command fzf -ErrorAction SilentlyContinue) {
    function Invoke-FzfHistory {
        $history = (Get-PSReadLineOption).HistorySavePath
        if (-not (Test-Path $history)) { return }
        $sel = Get-Content $history -Tail 5000 | Select-Object -Unique | fzf --tac --height 40% --reverse
        if ($sel) { [Microsoft.PowerShell.PSConsoleReadLine]::Insert($sel) }
    }
    function Invoke-FzfFile {
        $sel = Get-ChildItem -File -Recurse -ErrorAction SilentlyContinue |
            ForEach-Object { $_.FullName } | fzf --height 40% --reverse
        if ($sel) { [Microsoft.PowerShell.PSConsoleReadLine]::Insert($sel) }
    }
    function Invoke-FzfCd {
        $sel = Get-ChildItem -Directory -Recurse -ErrorAction SilentlyContinue |
            ForEach-Object { $_.FullName } | fzf --height 40% --reverse
        if ($sel) { Set-Location $sel }
    }
}

# ============================================================
# PSReadLine — Fish-style suggestions & completion
# ============================================================
Set-PSReadLineOption -EditMode Emacs
# CompletionPredictor: inline predictions also from the completion engine
# (directory paths, commands...), like fish. History keeps priority.
# Import only in a real interactive terminal: the native plugin waits
# forever when there is no console attached (CI, redirected output).
$script:Interactive = -not [Console]::IsOutputRedirected
if ($script:Interactive -and (Get-Module -ListAvailable CompletionPredictor -ErrorAction SilentlyContinue)) {
    Import-Module CompletionPredictor
}
# PathPredictor (custom): inline suggestion for bare sub-directory prefixes.
if (Get-Module -ListAvailable PathPredictor -ErrorAction SilentlyContinue) {
    Import-Module PathPredictor
}
if ($script:Interactive) {
    if ((Get-Module CompletionPredictor) -or (Get-Module PathPredictor)) {
        Set-PSReadLineOption -PredictionSource HistoryAndPlugin
    } else {
        Set-PSReadLineOption -PredictionSource History
    }
    Set-PSReadLineOption -PredictionViewStyle InlineView
}
Set-PSReadLineOption -HistorySaveStyle SaveIncrementally
Set-PSReadLineOption -HistoryNoDuplicates
Set-PSReadLineOption -MaximumHistoryCount 50000
Set-PSReadLineOption -HistorySearchCursorMovesToEnd
Set-PSReadLineOption -CompletionQueryItems 100
Set-PSReadLineOption -ShowToolTips

# Colors (Catppuccin Mocha compatible)
Set-PSReadLineOption -Colors @{
    InlinePrediction   = '#585b70'
    Command            = '#89b4fa'
    Parameter          = '#89dceb'
    Variable           = '#cdd6f4'
    String             = '#a6e3a1'
    Keyword            = '#cba6f7'
    Comment            = '#6c7086'
    Operator           = '#94e2d5'
    Type               = '#f9e2af'
    Number             = '#fab387'
    Member             = '#f5c2e7'
    Error              = '#f38ba8'
    Selection          = '#45475a'
    Emphasis           = '#f9e2af'
    Default            = '#cdd6f4'
    ContinuationPrompt = '#585b70'
}

# History search with arrows
Set-PSReadLineKeyHandler -Key UpArrow -Function HistorySearchBackward
Set-PSReadLineKeyHandler -Key DownArrow -Function HistorySearchForward
Set-PSReadLineKeyHandler -Key Ctrl+r -Function ReverseSearchHistory

# Accept suggestions
Set-PSReadLineKeyHandler -Key RightArrow -Function ForwardWord
Set-PSReadLineKeyHandler -Key Alt+RightArrow -Function ForwardWord
Set-PSReadLineKeyHandler -Key End -Function EndOfLine

# Tab: accept the inline suggestion (fish-style) when one is shown,
# otherwise open the completion menu.
Set-PSReadLineKeyHandler -Key Tab -ScriptBlock {
    param($key, $arg)
    $line = $null; $cursor = $null
    [Microsoft.PowerShell.PSConsoleReadLine]::GetBufferState([ref]$line, [ref]$cursor)
    [Microsoft.PowerShell.PSConsoleReadLine]::AcceptSuggestion()
    $line2 = $null; $cursor2 = $null
    [Microsoft.PowerShell.PSConsoleReadLine]::GetBufferState([ref]$line2, [ref]$cursor2)
    if ($line2 -eq $line -and $cursor2 -eq $cursor) {
        [Microsoft.PowerShell.PSConsoleReadLine]::MenuComplete()
    }
}
Set-PSReadLineKeyHandler -Key Shift+Tab -Function TabCompletePrevious

# Fish keybindings + kill ring
Set-PSReadLineKeyHandler -Key Ctrl+a -Function BeginningOfLine
Set-PSReadLineKeyHandler -Key Ctrl+e -Function EndOfLine
Set-PSReadLineKeyHandler -Key Ctrl+d -Function ViExit
Set-PSReadLineKeyHandler -Key Ctrl+l -Function ClearScreen
Set-PSReadLineKeyHandler -Key Ctrl+k -Function KillLine
Set-PSReadLineKeyHandler -Key Ctrl+u -Function BackwardKillLine
Set-PSReadLineKeyHandler -Key Ctrl+w -Function BackwardKillWord
Set-PSReadLineKeyHandler -Key Alt+d -Function KillWord
Set-PSReadLineKeyHandler -Key Ctrl+y -Function Yank
Set-PSReadLineKeyHandler -Key Alt+y -Function YankPop
Set-PSReadLineKeyHandler -Key Ctrl+z -Function Undo
Set-PSReadLineKeyHandler -Key Ctrl+Shift+z -Function Redo

# Toggle prediction view style (Ctrl+p; Ctrl+e stays EndOfLine, like fish)
Set-PSReadLineKeyHandler -Key Ctrl+p -ScriptBlock {
    $current = (Get-PSReadLineOption).PredictionViewStyle
    if ($current -eq 'InlineView') {
        Set-PSReadLineOption -PredictionViewStyle ListView
        Write-Host "`nVista: Lista" -ForegroundColor Yellow
    } else {
        Set-PSReadLineOption -PredictionViewStyle InlineView
        Write-Host "`nVista: Inline" -ForegroundColor Yellow
    }
    [Microsoft.PowerShell.PSConsoleReadLine]::InvokePrompt()
}

# fzf bindings override the defaults when fzf is available
if (Get-Command fzf -ErrorAction SilentlyContinue) {
    Set-PSReadLineKeyHandler -Key Ctrl+r -ScriptBlock { Invoke-FzfHistory }
    Set-PSReadLineKeyHandler -Key Ctrl+t -ScriptBlock { Invoke-FzfFile }
    Set-PSReadLineKeyHandler -Key Alt+c -ScriptBlock { Invoke-FzfCd }
}

# ============================================================
# fish-style abbreviations: abbr gco "git checkout"
# Expands on Space (anywhere) and on Enter (whole line).
# ============================================================
$AbbrFile = "$env:USERPROFILE\.abbrs.tsv"
$global:Abbrs = @{}
if (Test-Path $AbbrFile) {
    Get-Content $AbbrFile | ForEach-Object {
        $pair = $_ -split "`t", 2
        if ($pair.Count -eq 2) { $global:Abbrs[$pair[0]] = $pair[1] }
    }
}
function abbr {
    param(
        [switch]$Add,
        [Alias('e')][switch]$Erase,
        [Parameter(Position = 0)][string]$Name,
        [Parameter(Position = 1, ValueFromRemainingArguments)][string[]]$Words
    )
    if (-not $Name) {
        $global:Abbrs.GetEnumerator() | Sort-Object Key |
            Format-Table @{ n = 'abbr'; e = { $_.Key } }, @{ n = 'expansion'; e = { $_.Value } } -AutoSize |
            Out-String
        return
    }
    if ($Erase) { $global:Abbrs.Remove($Name) }
    else { $global:Abbrs[$Name] = ($Words -join ' ') }
    $lines = @($global:Abbrs.GetEnumerator() | Sort-Object Key | ForEach-Object { "$($_.Key)`t$($_.Value)" })
    [System.IO.File]::WriteAllLines($AbbrFile, [string[]]$lines)
}
Set-PSReadLineKeyHandler -Key Spacebar -ScriptBlock {
    param($key, $arg)
    $line = $null; $cursor = $null
    [Microsoft.PowerShell.PSConsoleReadLine]::GetBufferState([ref]$line, [ref]$cursor)
    $before = $line.Substring(0, $cursor)
    if ($before -match '^(.*?)(\S+)$') {
        $prefix = $Matches[1]; $token = $Matches[2]
        if ($global:Abbrs.ContainsKey($token)) {
            $expanded = $global:Abbrs[$token]
            [Microsoft.PowerShell.PSConsoleReadLine]::Replace(0, $before.Length, $prefix + $expanded)
            [Microsoft.PowerShell.PSConsoleReadLine]::SetCursorPosition(($prefix + $expanded).Length)
        }
    }
    [Microsoft.PowerShell.PSConsoleReadLine]::Insert(' ')
}
Set-PSReadLineKeyHandler -Key Enter -ScriptBlock {
    param($key, $arg)
    $line = $null; $cursor = $null
    [Microsoft.PowerShell.PSConsoleReadLine]::GetBufferState([ref]$line, [ref]$cursor)
    $trimmed = $line.Trim()
    if ($global:Abbrs.ContainsKey($trimmed)) {
        [Microsoft.PowerShell.PSConsoleReadLine]::Replace(0, $line.Length, $global:Abbrs[$trimmed])
        [Microsoft.PowerShell.PSConsoleReadLine]::GetBufferState([ref]$line, [ref]$cursor)
        $trimmed = $line.Trim()
    }
    # fish-style implicit cd: a bare directory name with no arguments enters it
    # (see fish-shell/src/parse_execution.rs:759-769).
    if ($trimmed -and $trimmed -notmatch '\s' -and
        -not (Get-Command -Name $trimmed -ErrorAction SilentlyContinue) -and
        (Test-Path -LiteralPath $trimmed -PathType Container)) {
        $quoted = $trimmed -replace "'", "''"
        [Microsoft.PowerShell.PSConsoleReadLine]::Replace(0, $line.Length, "Set-Location -LiteralPath '$quoted'")
    }
    [Microsoft.PowerShell.PSConsoleReadLine]::AcceptLine()
}

# ============================================================
# Docker & npm completions
# ============================================================
Register-ArgumentCompleter -Native -CommandName docker -ScriptBlock {
    param($commandName, $parameterName, $wordToComplete, $commandAst, $cursorPosition)
    $cmds = @('attach','build','commit','cp','create','diff','events','exec','export','history','images','import','info','inspect','kill','load','login','logs','pause','port','ps','pull','push','rename','restart','rm','rmi','run','save','search','start','stats','stop','tag','top','unpause','update','version','volume','wait')
    $w = $wordToComplete -replace '^-',''
    $cmds | Where-Object { $_ -like "$w*" } | ForEach-Object {
        [System.Management.Automation.CompletionResult]::new($_, $_, 'ParameterValue', "docker $_")
    }
}

Register-ArgumentCompleter -Native -CommandName npm -ScriptBlock {
    param($commandName, $parameterName, $wordToComplete, $commandAst, $cursorPosition)
    $cmds = @('access','audit','bin','bugs','cache','ci','config','dedupe','deprecate','diff','dist-tag','docs','doctor','edit','exec','explore','fund','help','init','install','link','login','ls','org','outdated','owner','pack','ping','pkg','prefix','profile','prune','publish','query','rebuild','repo','restart','root','run-script','search','set','star','start','stop','team','test','token','uninstall','update','version','view','whoami')
    $w = $wordToComplete -replace '^-',''
    $cmds | Where-Object { $_ -like "$w*" } | ForEach-Object {
        [System.Management.Automation.CompletionResult]::new($_, $_, 'ParameterValue', "npm $_")
    }
}

# ============================================================
# Directory history (Fish-style, append-only — ~1ms per command)
# ============================================================
$DirHistoryFile = "$env:USERPROFILE\.dir_history.tsv"

Set-PSReadLineOption -AddToHistoryHandler {
    param([string]$line)
    $blacklist = @('password', 'secret', 'token', 'key')
    foreach ($word in $blacklist) {
        if ($line -match $word) { return $false }
    }
    if ($line -notmatch '^(cd|ls|dir|clear|cls|exit|history|reload)\b' -and $line.Trim()) {
        "$((Get-Location).Path)`t$line" | Add-Content -Path $DirHistoryFile -Encoding UTF8
    }
    return $true
}

function Get-DirHistory {
    $cwd = (Get-Location).Path
    if (-not (Test-Path $DirHistoryFile)) { return @() }
    $prefix = "$cwd`t"
    @(Get-Content $DirHistoryFile -Tail 5000 |
        Where-Object { $_.StartsWith($prefix) } |
        ForEach-Object { $_.Substring($prefix.Length) } |
        Select-Object -Last 20)
}

function dir-history {
    $cmds = Get-DirHistory
    if ($cmds.Count -eq 0) {
        Write-Host "No hay historial en este directorio" -ForegroundColor DarkGray
        return
    }
    Write-Host "`nHistorial de: $((Get-Location).Path)" -ForegroundColor Cyan
    $cmds | ForEach-Object { Write-Host "  $_" -ForegroundColor White }
    Write-Host ""
}

# ============================================================
# Aliases
# ============================================================
Set-Alias -Name g -Value git
Set-Alias -Name grep -Value Select-String
Set-Alias -Name touch -Value New-Item

# ============================================================
# Utility functions
# ============================================================
function .. { Set-Location .. }
function ... { Set-Location ../.. }
function .... { Set-Location ../../.. }
function mkcd { param($path) New-Item -ItemType Directory -Path $path -Force | Set-Location }

# fish_add_path equivalent: dedup and prepend (or append) a directory
function Add-Path {
    param(
        [Parameter(Mandatory)][string]$Path,
        [switch]$Append
    )
    if (-not (Test-Path $Path)) { return }
    $parts = @($env:PATH -split ';' | Where-Object { $_ -and $_ -ne $Path })
    $env:PATH = if ($Append) { (@($parts) + $Path) -join ';' } else { (@($Path) + $parts) -join ';' }
}

# fish funced/fish_config equivalent: edit the profile and reload
function Edit-Profile {
    $editor = if (Get-Command code -ErrorAction SilentlyContinue) { 'code' }
              elseif ($env:EDITOR) { $env:EDITOR }
              else { 'notepad' }
    & $editor $PROFILE
}
function reload { . $PROFILE }
function Get-MyIP { (Invoke-WebRequest -Uri "https://api.ipify.org" -UseBasicParsing).Content }

# Diagnostic for PathPredictor: run in a fresh terminal and share the output.
function Test-PathPredictor {
    param([string]$Prefix = 'doc')
    "PowerShell:        $($PSVersionTable.PSVersion)"
    "PathPredictor:     $([bool](Get-Module PathPredictor))"
    if (-not (Get-Module PathPredictor)) { return }
    $impls = @(Get-PSSubsystem -Kind CommandPredictor -ErrorAction SilentlyContinue).Implementations
    "Predictores:       " + (($impls | ForEach-Object { $_.Name }) -join ', ')
    "PredictionSource:  $((Get-PSReadLineOption).PredictionSource)"
    "Location:          $((Get-Location).Path)"
    $tokens = $null; $errors = $null
    $ast = [System.Management.Automation.Language.Parser]::ParseInput($Prefix, [ref]$tokens, [ref]$errors)
    $client = [System.Management.Automation.Subsystem.Prediction.PredictionClient]::new(
        'diag', [System.Management.Automation.Subsystem.Prediction.PredictionClientKind]::Terminal)
    $client.CurrentLocation = $PWD
    $ctx = [System.Management.Automation.Subsystem.Prediction.PredictionContext]::new($ast, $tokens)
    $pkg = [PathPredictor.PathCommandPredictor]::new().GetSuggestion(
        $client, $ctx, [System.Threading.CancellationToken]::None)
    "Sugerencias '$Prefix': " + (($pkg.SuggestionEntries | ForEach-Object { $_.SuggestionText }) -join ' | ')
}

# ============================================================
# PATH
# ============================================================
$env:PATH += ";C:\Program Files\WezTerm;C:\msys64\usr\bin"
