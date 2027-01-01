#Requires -Version 5.1
# This profile is created by Chawye Hsu, licensed under the MIT license.
# NOTES: Save it with `UTF-8 with BOM` or it will break on PowerShell ISE.
#------------------------------------------------------------------------------#
# Support Platforms:
#     Windows: WindowsPowerShell 5.1 or PowerShell 6+
# macOS/Linux: PowerShell 6+ (PowerShell 7 is recommended)
#------------------------------------------------------------------------------#
# Set-StrictMode -Version 3.0


#-----------------------#
#   Internal functions  #
#-----------------------#
function Test-IsNotWindows {
    return ((Test-Path Variable:\IsWindows) -and (-not $IsWindows))
}
function Add-ToPath {
    <#
    .SYNOPSIS
        Add an item to the PATH environment variable.
    .DESCRIPTION
        This function will add the given path item to the PATH environment
        variable if it doesn't exist, else it will do nothing.
    .PARAMETER Path
        The path item to add to the PATH environment variable.
    .PARAMETER AllowNotExist
        Force to add the path item to the PATH environment variable.
        By default, the path item will not be added if it doesn't exist.
    #>
    [CmdletBinding()]
    param (
        [Parameter(Mandatory = $true, Position = 0)]
        [ValidateNotNullOrEmpty()]
        [string]
        $Path,
        [switch]
        $AllowNotExist
    )

    if ((Test-Path $Path) -or $AllowNotExist) {
        $PathAlreadyAdded = "$env:PATH".ToLower() -like "*$Path*".ToLower()
        if (-not $PathAlreadyAdded) {
            $PathSeparator = [IO.Path]::PathSeparator
            $env:PATH = "$Path$PathSeparator$env:PATH"
        }
    }
}
function Get-NormalizedPath {
    <#
    .SYNOPSIS
        Get the normalized path of the given path.
    .DESCRIPTION
        This function is a wrapper of `Resolve-Path` cmdlet, which will return
        the normalized path of the given path even if the given path doesn't
        exist.
    .PARAMETER Path
        The path to normalize.
    #>
    [CmdletBinding()]
    param (
        [Parameter(Mandatory = $true, Position = 0)]
        [ValidateNotNullOrEmpty()]
        [string]
        $Path
    )

    # from: https://stackoverflow.com/a/12605755/3651279
    $out = Resolve-Path $Path -ErrorAction SilentlyContinue -ErrorVariable _err
    # Return the `resolved` inputPath even if it's not exist
    if (-not $out) { $out = $_err[0].TargetObject }
    return $out
}
function Test-Command {
    <#
    .SYNOPSIS
        Test if the given command exists.
    .PARAMETER Command
        The command to check.
    #>
    [CmdletBinding()]
    param (
        [Parameter(Mandatory = $true, Position = 0)]
        [ValidateNotNullOrEmpty()]
        [string]
        $Command
    )

    return [bool](Get-Command -Name $Command `
            -CommandType Application -ErrorAction SilentlyContinue)
}
function Get-FirstNonEmpty {
    <#
    .SYNOPSIS
        Get the first non-empty value from the given values.
    .DESCRIPTION
        This function will return the first non-empty value from the given
        values.
    .PARAMETER Values
        The values to check.
    #>
    [CmdletBinding()]
    param (
        [Parameter(Mandatory = $true, Position = 0)]
        [AllowEmptyString()]
        [AllowNull()]
        [string[]]
        $Values
    )

    return $Values | Where-Object { -not [String]::IsNullOrEmpty($_) } | Select-Object -First 1
}


#-----------------------#
#   Internal variables  #
#-----------------------#
# Define an UNIform $HOME variable in the scope of this script.
# $env:USERPROFILE goes first since $env:HOME might be defined in Windows.
$Script:UNI_HOME = Get-FirstNonEmpty -Values @(
    $env:USERPROFILE, # Windows
    $env:HOME, # Unix-like
    [System.Environment]::GetFolderPath([System.Environment+SpecialFolder]::UserProfile) # Fallback via .NET API
)


#-----------------------#
# PowerShell PSReadLine #
#-----------------------#
# readline implementation for PowerShell
# - links:
#     https://github.com/PowerShell/PSReadLine
#     https://learn.microsoft.com/en-us/powershell/module/psreadline/about/about_psreadline
# Most features are only available in PSReadLine v2+, hence older versions are not
# supported and will be skipped.
$_PSReadLineVersion = (Get-Module -Name 'PSReadline').Version
if ($_PSReadLineVersion.Major -ge 2) {
    ## Key bindings:
    # see: https://github.com/PowerShell/PSReadLine/blob/master/PSReadLine/KeyBindings.cs
    # Command history search/completion
    Set-PSReadLineOption -HistorySearchCursorMovesToEnd
    Set-PSReadLineKeyHandler -Key Tab -Function MenuComplete
    # Cursor movement and text manipulation
    Set-PSReadLineKeyHandler -Key DownArrow -Function HistorySearchForward
    Set-PSReadLineKeyHandler -Key UpArrow -Function HistorySearchBackward
    Set-PSReadLineKeyHandler -Key Alt+h -Function BackwardChar
    Set-PSReadLineKeyHandler -Key Alt+l -Function ForwardChar
    Set-PSReadLineKeyHandler -Key Alt+f -Function ForwardWord
    Set-PSReadLineKeyHandler -Key Alt+s -Function BackwardWord
    Set-PSReadLineKeyHandler -Key Alt+b -Function BeginningOfLine
    Set-PSReadLineKeyHandler -Key Ctrl+a -Function SelectAll
    Set-PSReadLineKeyHandler -Key Ctrl+x -Function Cut
    Set-PSReadLineKeyHandler -Key Ctrl+z -Function Undo
    Set-PSReadLineKeyHandler -Key Ctrl+y -Function Redo
    Set-PSReadLineKeyHandler -Key Alt+LeftArrow -Function BackwardWord
    Set-PSReadLineKeyHandler -Key Alt+RightArrow -Function ForwardWord
    Set-PSReadLineKeyHandler -Key Ctrl+Shift+LeftArrow -Function SelectBackwardWord
    Set-PSReadLineKeyHandler -Key Ctrl+Shift+RightArrow -Function SelectForwardWord
    Set-PSReadLineKeyHandler -Key Shift+Insert -Function Paste
    Set-PSReadLineKeyHandler -Key Alt+Backspace -Function BackwardKillWord
    Set-PSReadLineKeyHandler -Key Alt+Delete -Function KillWord
    Set-PSReadLineKeyHandler -Key Ctrl+Backspace -Function BackwardKillLine
    Set-PSReadLineKeyHandler -Key Ctrl+Delete -Function KillLine
    # (TODO: this doesn't seem to work on non-Windows platforms)
    Set-PSReadLineKeyHandler -Key Alt+Shift+Backspace -Function BackwardKillLine
    Set-PSReadLineKeyHandler -Key Alt+Shift+Delete -Function KillLine
    # Copy selected text to clipboard
    Set-PSReadLineKeyHandler -Chord 'Ctrl+d,Ctrl+c' -Function CaptureScreen

    Set-PSReadLineKeyHandler -Key Alt+e -Function HistorySearchBackward
    Set-PSReadLineKeyHandler -Key Alt+d -Function HistorySearchForward

    ## EndOfLineOrAcceptSuggestion
    # A more convenient key binding for accepting suggestions or moving to end
    # of line, instead of the default `RightArrow` key.
    # ref: https://github.com/PowerShell/PSReadLine/issues/3705
    Set-PSReadLineKeyHandler -Key Alt+n `
        -BriefDescription EndOfLineOrAcceptSuggestion `
        -LongDescription 'Move the cursor to the end of the current editing line or accept the suggestion' `
        -ScriptBlock {
        param($key, $arg)

        $line = $null
        $cursor = $null
        [Microsoft.PowerShell.PSConsoleReadLine]::GetBufferState([ref]$line, [ref]$cursor)

        if ($cursor -eq $line.Length) {
            [Microsoft.PowerShell.PSConsoleReadLine]::AcceptSuggestion($key, $arg)
        } else {
            [Microsoft.PowerShell.PSConsoleReadLine]::EndOfLine($key, $arg)
        }
    }

    ## Predictive IntelliSense
    # It was introduced in v2.1.0, and enabled by default starting from v2.2.6
    # Refs:
    #   https://learn.microsoft.com/en-us/powershell/scripting/learn/shell/using-predictors
    #   https://github.com/PowerShell/PSReadLine/pull/3351
    # For PSReadLine versions from 2.1.0 to 2.2.5, we need to enable it manually
    # according to the PSReadLine version.
    if (($_PSReadLineVersion -ge '2.1.0') -and ($_PSReadLineVersion -lt '2.2.6')) {
        Set-PSReadLineOption -PredictionSource History

        # For PowerShell 7.2+ with PSReadLine versions from 2.2.0 to 2.2.5
        if ((($PSVersionTable.PSVersion.Major -ge 7) -and
            ($PSVersionTable.PSVersion.Minor -ge 2)) -and
            ($_PSReadLineVersion.Minor -ge 2)) {
            Set-PSReadLineOption -PredictionSource HistoryAndPlugin
        }
    }

    ## CompletionPredictor (requires PS7.2+ and PSReadLine v2.2.2+)
    # This experimental module needs to be installed manually
    # Ref: https://github.com/PowerShell/CompletionPredictor
    if ((($PSVersionTable.PSVersion.Major -ge 7) -and
        ($PSVersionTable.PSVersion.Minor -ge 2)) -and
        ($_PSReadLineVersion.Minor -ge 2) -and
        ($_PSReadLineVersion.Build -ge 2) -and
        (Get-Module -Name 'CompletionPredictor' -ListAvailable)) {
        Import-Module -Name CompletionPredictor
    }

    ## Smart Insert/Delete
    # Ref: https://github.com/PowerShell/PSReadLine/blob/master/PSReadLine/SamplePSReadLineProfile.ps1
    # The next four key handlers are designed to make entering matched quotes
    # parens, and braces a nicer experience.  I'd like to include functions
    # in the module that do this, but this implementation still isn't as smart
    # as ReSharper, so I'm just providing it as a sample.
    Set-PSReadLineKeyHandler -Key '"', "'" `
        -BriefDescription SmartInsertQuote `
        -LongDescription 'Insert paired quotes if not already on a quote' `
        -ScriptBlock {
        param($key, $arg)

        $quote = $key.KeyChar

        $selectionStart = $null
        $selectionLength = $null
        [Microsoft.PowerShell.PSConsoleReadLine]::GetSelectionState(`
                [ref]$selectionStart, [ref]$selectionLength)

        $line = $null
        $cursor = $null
        [Microsoft.PowerShell.PSConsoleReadLine]::GetBufferState(`
                [ref]$line, [ref]$cursor)

        # If text is selected, just quote it without any smarts
        if ($selectionStart -ne -1) {
            [Microsoft.PowerShell.PSConsoleReadLine]::Replace(`
                    $selectionStart, $selectionLength, $quote +
                $line.SubString($selectionStart, $selectionLength) + $quote)
            [Microsoft.PowerShell.PSConsoleReadLine]::SetCursorPosition(`
                    $selectionStart + $selectionLength + 2)
            return
        }

        $ast = $null
        $tokens = $null
        $parseErrors = $null
        [Microsoft.PowerShell.PSConsoleReadLine]::GetBufferState(`
                [ref]$ast, [ref]$tokens, [ref]$parseErrors, [ref]$null)

        function FindToken {
            param($tokens, $cursor)

            foreach ($token in $tokens) {
                if ($cursor -lt $token.Extent.StartOffset) { continue }
                if ($cursor -lt $token.Extent.EndOffset) {
                    $result = $token
                    $token = $token -as [System.Management.Automation.Language.StringExpandableToken]
                    if ($token) {
                        $nested = FindToken $token.NestedTokens $cursor
                        if ($nested) { $result = $nested }
                    }

                    return $result
                }
            }
            return $null
        }

        $token = FindToken $tokens $cursor

        # If we're on or inside a **quoted** string token (so not generic), we need to be smarter
        if ($token -is [System.Management.Automation.Language.StringToken] -and
            $token.Kind -ne [System.Management.Automation.Language.TokenKind]::Generic) {
            # If we're at the start of the string, assume we're inserting a new string
            if ($token.Extent.StartOffset -eq $cursor) {
                [Microsoft.PowerShell.PSConsoleReadLine]::Insert("$quote$quote ")
                [Microsoft.PowerShell.PSConsoleReadLine]::SetCursorPosition($cursor + 1)
                return
            }

            # If we're at the end of the string, move over the closing quote if present.
            if ($token.Extent.EndOffset -eq ($cursor + 1) -and $line[$cursor] -eq $quote) {
                [Microsoft.PowerShell.PSConsoleReadLine]::SetCursorPosition($cursor + 1)
                return
            }
        }

        if ($null -eq $token -or
            $token.Kind -eq [System.Management.Automation.Language.TokenKind]::RParen -or
            $token.Kind -eq [System.Management.Automation.Language.TokenKind]::RCurly -or
            $token.Kind -eq [System.Management.Automation.Language.TokenKind]::RBracket) {
            if ($line[0..$cursor].Where{ $_ -eq $quote }.Count % 2 -eq 1) {
                # Odd number of quotes before the cursor, insert a single quote
                [Microsoft.PowerShell.PSConsoleReadLine]::Insert($quote)
            } else {
                # Insert matching quotes, move cursor to be in between the quotes
                [Microsoft.PowerShell.PSConsoleReadLine]::Insert("$quote$quote")
                [Microsoft.PowerShell.PSConsoleReadLine]::SetCursorPosition($cursor + 1)
            }
            return
        }

        if ($token.Extent.StartOffset -eq $cursor) {
            if ($token.Kind -eq [System.Management.Automation.Language.TokenKind]::Generic -or
                $token.Kind -eq [System.Management.Automation.Language.TokenKind]::Identifier -or
                $token.Kind -eq [System.Management.Automation.Language.TokenKind]::Variable -or
                $token.TokenFlags.hasFlag([TokenFlags]::Keyword)) {
                $end = $token.Extent.EndOffset
                $len = $end - $cursor
                [Microsoft.PowerShell.PSConsoleReadLine]::Replace($cursor, $len, $quote +
                    $line.SubString($cursor, $len) + $quote)
                [Microsoft.PowerShell.PSConsoleReadLine]::SetCursorPosition($end + 2)
                return
            }
        }

        # We failed to be smart, so just insert a single quote
        [Microsoft.PowerShell.PSConsoleReadLine]::Insert($quote)
    }
    Set-PSReadLineKeyHandler -Key '(', '{', '[' `
        -BriefDescription InsertPairedBraces `
        -LongDescription 'Insert matching braces' `
        -ScriptBlock {
        param($key, $arg)

        $closeChar = switch ($key.KeyChar) {
            <#case#> '(' { [char]')'; break }
            <#case#> '{' { [char]'}'; break }
            <#case#> '[' { [char]']'; break }
        }

        $selectionStart = $null
        $selectionLength = $null
        [Microsoft.PowerShell.PSConsoleReadLine]::GetSelectionState(`
                [ref]$selectionStart, [ref]$selectionLength)

        $line = $null
        $cursor = $null
        [Microsoft.PowerShell.PSConsoleReadLine]::GetBufferState(`
                [ref]$line, [ref]$cursor)

        if ($selectionStart -ne -1) {
            # Text is selected, wrap it in brackets
            [Microsoft.PowerShell.PSConsoleReadLine]::Replace(`
                    $selectionStart, $selectionLength, $key.KeyChar +
                $line.SubString($selectionStart, $selectionLength) + $closeChar)
            [Microsoft.PowerShell.PSConsoleReadLine]::SetCursorPosition(`
                    $selectionStart + $selectionLength + 2)
        } else {
            # No text is selected, insert a pair
            [Microsoft.PowerShell.PSConsoleReadLine]::Insert("$($key.KeyChar)$closeChar")
            [Microsoft.PowerShell.PSConsoleReadLine]::SetCursorPosition($cursor + 1)
        }
    }
    Set-PSReadLineKeyHandler -Key ')', ']', '}' `
        -BriefDescription SmartCloseBraces `
        -LongDescription 'Insert closing brace or skip' `
        -ScriptBlock {
        param($key, $arg)

        $line = $null
        $cursor = $null
        [Microsoft.PowerShell.PSConsoleReadLine]::GetBufferState([ref]$line, [ref]$cursor)

        if ($line[$cursor] -eq $key.KeyChar) {
            [Microsoft.PowerShell.PSConsoleReadLine]::SetCursorPosition($cursor + 1)
        } else {
            [Microsoft.PowerShell.PSConsoleReadLine]::Insert("$($key.KeyChar)")
        }
    }
    Set-PSReadLineKeyHandler -Key Backspace `
        -BriefDescription SmartBackspace `
        -LongDescription 'Delete previous character or matching quotes/parens/braces' `
        -ScriptBlock {
        param($key, $arg)

        $line = $null
        $cursor = $null
        [Microsoft.PowerShell.PSConsoleReadLine]::GetBufferState([ref]$line, [ref]$cursor)

        if ($cursor -gt 0) {
            $toMatch = $null
            if ($cursor -lt $line.Length) {
                switch ($line[$cursor]) {
                    <#case#> '"' { $toMatch = '"'; break }
                    <#case#> "'" { $toMatch = "'"; break }
                    <#case#> ')' { $toMatch = '('; break }
                    <#case#> ']' { $toMatch = '['; break }
                    <#case#> '}' { $toMatch = '{'; break }
                }
            }

            if ($toMatch -ne $null -and $line[$cursor - 1] -eq $toMatch) {
                [Microsoft.PowerShell.PSConsoleReadLine]::Delete($cursor - 1, 2)
            } else {
                [Microsoft.PowerShell.PSConsoleReadLine]::BackwardDeleteChar($key, $arg)
            }
        }
    }

    ## Toggle Quotes
    # Ref: https://github.com/PowerShell/PSReadLine/blob/master/PSReadLine/SamplePSReadLineProfile.ps1
    # Each time you press Alt+', this key handler will change the token
    # under or before the cursor.  It will cycle through single quotes,
    # double quotes, or no quotes each time it is invoked.
    Set-PSReadLineKeyHandler -Key "Alt+'" `
        -BriefDescription ToggleQuoteArgument `
        -LongDescription 'Toggle quotes on the argument under the cursor' `
        -ScriptBlock {
        param($key, $arg)

        $ast = $null
        $tokens = $null
        $errors = $null
        $cursor = $null
        [Microsoft.PowerShell.PSConsoleReadLine]::GetBufferState(`
                [ref]$ast, [ref]$tokens, [ref]$errors, [ref]$cursor)

        $tokenToChange = $null
        foreach ($token in $tokens) {
            $extent = $token.Extent
            if ($extent.StartOffset -le $cursor -and
                $extent.EndOffset -ge $cursor) {
                $tokenToChange = $token

                # If the cursor is at the end (it's really 1 past the end) of
                # the previous token, we only want to change the previous token
                # if there is no token under the cursor
                if ($extent.EndOffset -eq $cursor -and $foreach.MoveNext()) {
                    $nextToken = $foreach.Current
                    if ($nextToken.Extent.StartOffset -eq $cursor) {
                        $tokenToChange = $nextToken
                    }
                }
                break
            }
        }

        if ($tokenToChange -ne $null) {
            $extent = $tokenToChange.Extent
            $tokenText = $extent.Text
            if ($tokenText[0] -eq '"' -and $tokenText[-1] -eq '"') {
                # Switch to no quotes
                $replacement = $tokenText.Substring(1, $tokenText.Length - 2)
            } elseif ($tokenText[0] -eq "'" -and $tokenText[-1] -eq "'") {
                # Switch to double quotes
                $replacement = '"' + $tokenText.Substring(1, $tokenText.Length - 2) + '"'
            } else {
                # Add single quotes
                $replacement = "'" + $tokenText + "'"
            }

            [Microsoft.PowerShell.PSConsoleReadLine]::Replace(
                $extent.StartOffset,
                $tokenText.Length,
                $replacement)
        }
    }

    ## Unicode Character Input
    # Allow you to type a Unicode code point, then pressing `Ctrl+d` twice to
    # transform it into a Unicode char.
    Set-PSReadLineKeyHandler -Chord 'Ctrl+d,Ctrl+d' `
        -BriefDescription ToUnicodeChar `
        -LongDescription "Transform Unicode code point into a UTF-16 encoded string" `
        -ScriptBlock {
        $buffer = $null
        $cursor = 0
        [Microsoft.PowerShell.PSConsoleReadLine]::GetBufferState([ref]$buffer, [ref]$cursor)

        # Match '0x' followed by 1-6 hex digits at the end of the buffer
        $match = [regex]::Match($buffer, '0x([0-9a-fA-F]{1,6})$')
        if ($match.Success) {
            $hex = $match.Groups[1].Value
            $number = 0
            $isNumber = [int]::TryParse(
                $hex,
                [System.Globalization.NumberStyles]::AllowHexSpecifier,
                $null,
                [ref]$number)

            if (-not $isNumber) {
                return
            }

            if ($number -le 0x10FFFF) {
                try {
                    $unicode = [char]::ConvertFromUtf32($number)
                    # Delete the matched hex string
                    $start = $match.Index
                    $length = $match.Length
                    [Console]::InputEncoding = [Console]::OutputEncoding = $OutputEncoding = [System.Text.Utf8Encoding]::new()
                    [Microsoft.PowerShell.PSConsoleReadLine]::Delete($start, $length)
                    [Microsoft.PowerShell.PSConsoleReadLine]::Insert($unicode)
                } catch {
                    # Ignore conversion errors
                }
            }
        }
    }
}


#--------------------------#
#   Environment Variables  #
#--------------------------#
$env:LANG = 'en_US.UTF-8'
$env:TZ = 'UTC-8'
$env:EDITOR = 'nano'
# XDG environment variables
$env:XDG_CONFIG_HOME = Get-FirstNonEmpty @($env:XDG_CONFIG_HOME, $(Get-NormalizedPath "$Script:UNI_HOME/.config"))
$env:XDG_CACHE_HOME = Get-FirstNonEmpty @($env:XDG_CACHE_HOME, $(Get-NormalizedPath "$Script:UNI_HOME/.cache"))
$env:XDG_DATA_HOME = Get-FirstNonEmpty @($env:XDG_DATA_HOME, $(Get-NormalizedPath "$Script:UNI_HOME/.local/share"))
$env:XDG_STATE_HOME = Get-FirstNonEmpty @($env:XDG_STATE_HOME, $(Get-NormalizedPath "$Script:UNI_HOME/.local/state"))
$env:PYTHONUTF8 = '1'
# Node.js COLOR
$env:FORCE_COLOR = 'true'
# Show git dirty state
$env:GIT_PS1_SHOWDIRTYSTATE = 1
# Skip system Git config: avoids a gix git.exe spawn (~150ms) per prompt on Windows
$env:GIT_CONFIG_NOSYSTEM = 1
# PATH updates
& {
    # macOS Homebrew
    if ($IsMacOS) {
        $brewPath = Get-NormalizedPath "/opt/homebrew/bin/brew"
        if (Test-Path $brewPath) {
            # less aggressive checks and upgrades on dependents
            $env:HOMEBREW_NO_INSTALLED_DEPENDENTS_CHECK=1
            $env:HOMEBREW_NO_ANALYTICS=1
            $env:HOMEBREW_NO_ENV_HINTS=1
            if (-not (Test-Path "$env:XDG_CACHE_HOME/.nodomestic")) {
                $env:HOMEBREW_BREW_GIT_REMOTE = "https://mirrors.nju.edu.cn/git/homebrew/brew.git"
                $env:HOMEBREW_API_DOMAIN = "https://mirrors.cernet.edu.cn/homebrew-bottles/api"
                $env:HOMEBREW_BOTTLE_DOMAIN = "https://mirrors.cernet.edu.cn/homebrew-bottles"
            }
            & "$brewPath" shellenv | Invoke-Expression
        }
    }

    # pixi global (put it at first to make pixi-installed tools the baseline)
    $pixiBinPath = Get-NormalizedPath "$Script:UNI_HOME/.pixi/bin"
    Add-ToPath $pixiBinPath
    # cargo bin
    $cargoHome = Get-FirstNonEmpty @($env:CARGO_HOME, $(Get-NormalizedPath "$Script:UNI_HOME/.cargo"))
    $cargoPath = Get-NormalizedPath "$cargoHome/bin"
    Add-ToPath $cargoPath
    # deno bin
    $denoBinPath = Get-NormalizedPath "$Script:UNI_HOME/.deno/bin"
    Add-ToPath $denoBinPath
    # dotnet
    $dotnetPath = Get-NormalizedPath "$Script:UNI_HOME/.dotnet/tools"
    Add-ToPath $dotnetPath
    # moonbit
    $moonbitBinPath = Get-NormalizedPath "$Script:UNI_HOME/.moon/bin"
    if (Test-Path $moonbitBinPath) {
        Add-ToPath $moonbitBinPath
    }
    # bun
    if (-not (Test-Command 'bun')) {
        $env:BUN_INSTALL = Get-NormalizedPath "$Script:UNI_HOME/.bun"
        $bunBinPath = Get-NormalizedPath "$env:BUN_INSTALL/bin"
        if (Test-Path $bunBinPath) {
            Add-ToPath $bunBinPath
        }
    }
    # .local bin (put it at last to make local tools have higher priority than others)
    $localBinPath = Get-NormalizedPath "$Script:UNI_HOME/.local/bin"
    Add-ToPath $localBinPath
}
if (-not (Test-Path "$env:XDG_CACHE_HOME/.nodomestic")) {
    # Rustup mirror
    if (Test-Command 'rustup') {
        $env:RUSTUP_DIST_SERVER = 'https://mirrors.cernet.edu.cn/rustup/'
        $env:RUSTUP_UPDATE_ROOT = 'https://mirrors.cernet.edu.cn/rustup/rustup'
    }
}
# LS_COLORS generated by `vivid` - https://github.com/sharkdp/vivid
if (Test-Command 'vivid') {
    $vividTheme = 'base16-selenized-black'
    if ($env:TERM_PROGRAM -in @('Apple_Terminal')) {
        # for terminals that don't support 24-bit colors
        $vividGenerated = $(vivid -m 8-bit generate $vividTheme 2>&1)
    } else {
        $vividGenerated = $(vivid generate $vividTheme 2>&1)
    }
    if ($vividGenerated -like 'Error*') {
        Write-Host "Error generating LS_COLORS with vivid: $vividGenerated" -ForegroundColor Red
    } else {
        # NOTE: BSD/macOS ls does not support `LS_COLORS`
        $env:LS_COLORS = $vividGenerated
    }
}
# XDG compliance
$env:GH_CONFIG_DIR = Get-NormalizedPath "$Script:UNI_HOME/.config/gh"
$env:NPM_CONFIG_USERCONFIG = Get-NormalizedPath "$env:XDG_CONFIG_HOME/npm/npmrc"
# Telemetry
$env:POWERSHELL_TELEMETRY_OPTOUT = 1
$env:DOTNET_CLI_TELEMETRY_OPTOUT = 1
$env:VCPKG_DISABLE_METRICS = 1
$env:VSCMD_SKIP_SENDTELEMETRY = 1
$env:MSEDGEDRIVER_TELEMETRY_OPTOUT = 1
## application flags
# sccache
$env:SCCACHE_CACHE_SIZE = Get-FirstNonEmpty @($env:SCCACHE_CACHE_SIZE, '20G')
$env:VOLTA_FEATURE_PNPM = 1
if (Test-Command 'zig') {
    $env:ZIG_GLOBAL_CACHE_DIR = Get-NormalizedPath "$env:XDG_CACHE_HOME/zig"
    $env:ZIG_LOCAL_CACHE_DIR = Get-NormalizedPath "$env:XDG_CACHE_HOME/zig-local"
}


#-----------------------#
#   PowerShell Aliases  #
#-----------------------#
function Exit-Shell { exit }
Set-Alias -Name ':q' -Value Exit-Shell -Option AllScope
# Efficient helpers
Set-Alias -Name 'c' -Value 'cls' -Option AllScope
# Get WAN ip
function Get-WanIp {
    param([Switch]$g)
    if (!$g) {
        return Invoke-RestMethod https://api.myip.la
    }
    (Invoke-RestMethod https://api.myip.la/en?json) | ConvertTo-Json
}
Set-Alias -Name 'wanip' -Value Get-WanIp -Option AllScope
# Quick terminal->explorer
# Detect platforms and specific explorer tool
$nativeOpenCommand = if ($IsMacOS) { '/usr/bin/open' } elseif ($IsLinux) { 'nautilus' } else { 'explorer' }
Set-Alias -Name 'open' -Value $nativeOpenCommand -Option AllScope
function Open-Here { & $nativeOpenCommand $(Get-Location) }
Set-Alias -Name 'here' -Value Open-Here -Option AllScope
# Show all environment variables, like `export`
function Get-AllEnv { Get-ChildItem env: }
Set-Alias -Name 'export' -Value Get-AllEnv -Option AllScope

# Remove PowerShell's troublesome built-in aliases
# NOTE: I'd like to use Remove-Alias, but it doesn't work in PowerShell 5.1
Remove-Item -Force 'Alias:\curl' -ErrorAction SilentlyContinue
Remove-Item -Force 'Alias:\wget' -ErrorAction SilentlyContinue
# 'r' is an alias for 'Invoke-History', for the R programming language
Remove-Item -Force 'Alias:\r' -ErrorAction SilentlyContinue
# 'ni' is an alias for 'New-Item', for github:antfu-collective/ni
Remove-Item -Force 'Alias:ni' -ErrorAction SilentlyContinue

function Invoke-PixiRun { & pixi run @args }
Set-Alias -Name 'px' -Value Invoke-PixiRun -Option AllScope
Set-Alias -Name 'oc' -Value 'opencode' -Option AllScope
function Invoke-ViewCondaFeedstock {
    param([string]$package)
    if (-not $package) {
        Write-Host "Jump to a conda-forge feedstock GitHub repository"
        Write-Host "Usage: cffs <package-name>"
        return
    }
    & gh rvw conda-forge/$package-feedstock
}
Set-Alias -Name 'cffs' -Value Invoke-ViewCondaFeedstock -Option AllScope

#-------------------------------#
#   Platform-specific Settings  #
#-------------------------------#
if (Test-IsNotWindows) {
    # While POSIX-compliant *nix utilities assume that the `PWD`
    # environment variable accurately reflects the current working
    # directory, PowerShell does not follow this convention.
    #
    # PowerShell is not merely a shell but a multithreaded automation
    # framework. It maintains its own notion of the working directory
    # at the process level, typically initialized to its startup location.
    #
    # PowerShell then exposes this internal state for its multithreaded
    # programming environment through the `$env:PWD` environment variable.
    # On *nix systems, this creates an insidious conflict: tools trust `PWD`
    # to follow POSIX semantics, but PowerShell provides a value derived from
    # its internal state instead. This discrepancy can lead to unexpected
    # behavior when invoking external utilities in PowerShell that rely on
    # the environment variable, expecially when using PowerShell as the
    # login/interactive shell.
    #
    # After digging into and reading some issues, it seems that there is
    # currently no better option than deleting `$env:PWD`. `SilentlyContinue`
    # used to suppress errors in case the variable has been removed already.
    #
    # refs:
    #  - https://github.com/PowerShell/PowerShell/issues/7388
    #  - https://github.com/PowerShell/PowerShell/issues/17149
    #  - https://github.com/PowerShell/PowerShell/issues/19446
    Remove-Item Env:PWD -ErrorAction SilentlyContinue
    # gpg requires this to display passphrase prompt
    $env:GPG_TTY = $(tty)

    if ($env:NAME) {
        $env:NAME = $env:NAME.Substring(0, 1).ToUpper() + $env:NAME.Substring(1).ToLower()
    }

    function Get-ChildItemWithLs {
        # Ignore some files that I don't want to see when calling ls command
        $lsIgnore = @(
            '$RECYCLE.BIN', 'System Volume Information'
        ) | ForEach-Object { "--ignore=$_" }

        # Find available ls executable
        $lsCmd = @('gls', '/bin/ls') | Where-Object {
            Get-Command -Name "$_" `
                -CommandType Application `
                -ErrorAction SilentlyContinue
        } | Select-Object -First 1
        # Call ls command
        if (($lsCmd -eq '/bin/ls') -and $IsMacOS) {
            # BSD/macOS ls
            & $lsCmd -F -G @args
        } else {
            # GNU ls
            & $lsCmd -F --group-directories-first --color @lsIgnore @args
        }
    }
    function Get-ChildItemWithLl { Get-ChildItemWithLs -lh @args }
    function Get-ChildItemWithLa { Get-ChildItemWithLs -lAh @args }
    # ls aliases
    Set-Alias -Name 'l' -Value Get-ChildItemWithLs -Option AllScope
    Set-Alias -Name 'ls' -Value Get-ChildItemWithLs -Option AllScope
    Set-Alias -Name 'la' -Value Get-ChildItemWithLa -Option AllScope
    Set-Alias -Name 'll' -Value Get-ChildItemWithLl -Option AllScope

    # Anaconda/Miniconda - https://docs.conda.io/en/latest
    if (Test-Command 'conda') {
        (& conda 'shell.powershell' 'hook') | Out-String | Invoke-Expression
    }

    # starship - https://github.com/starship/starship
    if (Test-Command 'starship') {
        # `--print-full-init` is explicitly used to avoid 2-phase init
        # overhead, see: https://github.com/starship/starship/issues/2637
        Invoke-Expression (& starship init powershell --print-full-init | Out-String)
    }

    # Override PSReadLine colors
    Set-PSReadLineOption -Colors @{
        "Command"   = [ConsoleColor]::Cyan
        "Comment"   = [ConsoleColor]::DarkGray
        "Keyword"   = [ConsoleColor]::DarkCyan
        "Member"    = [ConsoleColor]::DarkYellow
        "Number"    = [ConsoleColor]::Blue
        "Operator"  = [ConsoleColor]::Gray
        "Parameter" = [ConsoleColor]::White
        "String"    = [ConsoleColor]::Green
        "Type"      = [ConsoleColor]::Magenta
        "Variable"  = [ConsoleColor]::White
        # "Emphasis"  = [ConsoleColor]::DarkMagenta
        # "Error"     = [ConsoleColor]::DarkRed
    }
} else {
    $env:COMPUTERNAME = $env:COMPUTERNAME.Substring(0, 1).ToUpper() + $env:COMPUTERNAME.Substring(1).ToLower()
    # Define Scoop home
    $SCOOP_HOME = "$Script:UNI_HOME\scoop"

    # `pinentry-wukong` requires this to display passphrase prompt in tty/tui mode
    if (Test-Command 'pinentry-wukong') {
        $env:GPG_TTY = "/conhost/$PID"
    }

    # The expandable variable `%SCOOP_PATH%` is not getting expanded when shell-in
    # from SSH, and I have no idea why. As a workaround, replace it with the actual
    # path when detecting SSH session.
    if ($env:SSH_TTY -and $env:SCOOP_PATH) {
        $env:PATH = $env:PATH -replace '%SCOOP_PATH%',$env:SCOOP_PATH
    }

    # env Path update
    & {
        # dotnet
        $env:DOTNET_ROOT = "$env:LocalAppData\Microsoft\dotnet"
        Add-ToPath $env:DOTNET_ROOT -AllowNotExist
    }

    # Replace Windows PowerShell `ls` command with GNU `ls` command,
    # it's bundled with git-for-windows, installed via Scoop
    function Get-ChildItemWithLs {
        # Ignore some files that I don't want to see when calling ls command
        $lsIgnore = "'{0}'" -f (@(
                '_viminfo', 'navdb.csv', 'NTUSER*', 'ntuser*', 'Application*Data*',
                'Local*Settings*', 'My*Documents*', 'NetHood*', 'PrintHood*',
                'Recent*', 'SendTo*', 'Templates*', 'Cookies*', 'iCloudDrive*',
                'desktop.ini', 'Thumbs.db', 'Start*Menu', 'Saved*Games',
                'Creative*Cloud*Files', '3D*Objects'
            ) -join "','")
        # Find available ls executable
        $lsExe = @(
            "$SCOOP_HOME\apps\git\current\usr\bin\ls.exe",
            "$SCOOP_HOME\apps\git-with-openssh\current\usr\bin\ls.exe",
            "$SCOOP_HOME\apps\mingit\current\usr\bin\ls.exe"
        ) | Where-Object { Test-Path $_ } | Select-Object -First 1

        # Call ls command
        & $lsExe -F --group-directories-first --color --ignore="{$lsIgnore}" @args
    }
    function Get-ChildItemWithLl { Get-ChildItemWithLs -lh @args }
    function Get-ChildItemWithLa { Get-ChildItemWithLs -lAh @args }
    # ls aliases
    Set-Alias -Name 'l' -Value Get-ChildItemWithLs -Option AllScope
    Set-Alias -Name 'ls' -Value Get-ChildItemWithLs -Option AllScope
    Set-Alias -Name 'la' -Value Get-ChildItemWithLa -Option AllScope
    # pshazz force setting `ll` as an alias of `ls`, disable pshazz aliases
    # plugin to avoid this behavior
    Set-Alias -Name 'll' -Value Get-ChildItemWithLl -Option AllScope

    ## CLI hooks & Tab completions
    # Anaconda/Miniconda - https://docs.conda.io/en/latest
    #  NOTES: This must be loaded before `pshazz`, since it also changes prompt
    if (Test-Command 'conda') {
        (& conda 'shell.powershell' 'hook') | Out-String | Invoke-Expression
    }
    # mamba/mircomamba - https://github.com/mamba-org/mamba
    if ($Env:MAMBA_EXE -and $Env:MAMBA_ROOT_PREFIX) {
        (& $Env:MAMBA_EXE 'shell' 'hook' -s 'powershell') | Out-String | Invoke-Expression
        # Alias `mamba` to `micromamba` if MAMBA_EXE is micromamba
        if ($Env:MAMBA_EXE -match 'micromamba') {
            Set-Alias -Name 'mamba' -Value 'micromamba' -Option AllScope
        }
    }
    # WinGet
    if (Test-Command 'winget') {
        Register-ArgumentCompleter -Native -CommandName winget -ScriptBlock {
            param($wordToComplete, $commandAst, $cursorPosition)
            [Console]::InputEncoding = [Console]::OutputEncoding = $OutputEncoding = [System.Text.Utf8Encoding]::new()
            $Local:word = $wordToComplete.Replace('"', '""')
            $Local:ast = $commandAst.ToString().Replace('"', '""')
            winget complete --word="$Local:word" --commandline "$Local:ast" --position $cursorPosition | ForEach-Object {
                [System.Management.Automation.CompletionResult]::new($_, $_, 'ParameterValue', $_)
            }
        }
    }
    # Scoop - https://github.com/Moeologist/scoop-completion
    if (Test-Path "$SCOOP_HOME\modules\scoop-completion") {
        Import-Module "$SCOOP_HOME\modules\scoop-completion"
    }

    ## Prompt & Styles
    # pshazz - https://github.com/lukesampson/pshazz
    if (Test-Command 'pshazz') {
        pshazz init
    }
    # starship - https://github.com/starship/starship (Windows Terminal only)
    if ((Test-Command 'starship.exe') -and ($env:WT_SESSION -or $env:TERM -like 'xterm-*')) {
        # `--print-full-init` is explicitly used to avoid 2-phase init
        # overhead, see: https://github.com/starship/starship/issues/2637
        Invoke-Expression (& starship init powershell --print-full-init | Out-String)
    }
    # concfg - https://github.com/lukesampson/concfg
    if ((-not $env:WT_SESSION) -and (Test-Command 'concfg')) {
        concfg tokencolor -n enable
    }
}


#----------------------------------------#
#   CLI tools settings across platforms  #
#----------------------------------------#
if (Test-Command 'bat') {
    $env:BAT_CONFIG_PATH = Get-NormalizedPath "$Script:UNI_HOME/.config/bat/config"
    Set-Alias -Name 'cat' -Value 'bat' -Option AllScope

    # brew integration on macOS
    if ($IsMacOS -and (Test-Command 'brew')) {
        $env:HOMEBREW_BAT='1'
    }
}

if (Test-Command 'zoxide') {
    # https://starship.rs/advanced-config/#change-window-title
    function Invoke-Starship-PreCommand {
        $host.ui.RawUI.WindowTitle = "$(Split-Path -Leaf (Get-Location))"
    }

    # Requires zoxide v0.9.1+, and it should be placed after `starship` init
    Invoke-Expression (& { (zoxide init powershell | Out-String) })
    # Overwrite `cd` with `z`
    Set-Alias -Name 'cd' -Value 'z' -Option AllScope
}

## Tab-completions
@('k3d') | ForEach-Object {
    if (Test-Command $_) {
        (& $_ 'completion' 'powershell') | Out-String | Invoke-Expression
    }
}
@('gh', 'pixi') | ForEach-Object {
    if (Test-Command $_) {
        (& $_ 'completion' '-s' 'powershell') | Out-String | Invoke-Expression
    }
}
# Tab-completions autoload for tools written in Rust(clap-rs)
@('rustup', 'deno', 'volta', 'moonup') | ForEach-Object {
    if (Test-Command $_) {
        (& $_ 'completions' 'powershell') | Out-String | Invoke-Expression
    }
}
