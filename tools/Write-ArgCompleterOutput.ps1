#Requires -Version 7.5
[CmdletBinding()]
param()

begin {
    $ErrorActionPreference = 'Stop'
    Set-StrictMode -Version Latest

    function New-ArgCompleterObject {
        [CmdletBinding()]
        param (
            # Path to completer file
            [Parameter(Mandatory, ParameterSetName = 'Path')]
            [string]
            $Path,
            # String of completer code
            [Parameter(Mandatory, ParameterSetName = 'String')]
            [string]
            $Script,
            # Comment about the completer
            [Parameter(Mandatory)]
            [string]
            $Comment
        )
        end {

            $code =
                if ($Path) {
                    Get-Content -Path $Path -Raw
                }
                else {
                    $Script
                }
            $commentFull = "#region $Comment" 
            [PSCustomObject]@{
                Script = $code
                Comment = $commentFull
            }

        }
    }
}
end {
    #region argument completer
    $argCompFiles = [System.Collections.Generic.List[psobject]]@()

    #region carapace completers first.
    # Disabling as it is too slow with its collection of commands on every completion init
    # Keep in mind `envPath.toml` wants `%APPDATA%\carapace\bin`
    # if (Get-Command carapace -CommandType Application -ErrorAction Ignore) {
    #     # Don't add environment helper functions
    #     $env:CARAPACE_ENV = 0
    #     # Exclude completions that conflict, already exist from software creator, or are slow.
    #     $env:CARAPACE_EXCLUDES = 'ls,bat,rg,fd,gh,chezmoi,glow,bb,dotnet,winget,get-env,set-env,unset-env,ov,sudo,cp,ps,cat,rm,mv,mkdir,code,code-insiders,op,strings,zellij,nvim,pwsh,powershell,docker,git'
    #     # Need to add this to the path before running script because there is logic in the script to add this to the process. Need to make the script more consistent
    #     # carapace golang binary uses forward slashes to check for path
    #     $carapaceCfgDir = $IsWindows ? "$env:APPDATA/carapace/bin" -replace '\\', '/' : "$env:HOME/.config/carapace/bin"
    #     # `PATH` env variable name is case sensitive on *nix systems and Windows is insensitive. Using _*nix_ casing.
    #     $env:PATH += "$([System.IO.Path]::PathSeparator)$carapaceCfgDir"
    #     $argCompFiles.Add( ( New-ArgCompleterObject -Script (carapace _carapace powershell | Out-String) -Comment 'Carapace Various Completions' ) )
    #     Remove-Item Env:\CARAPACE_ENV, Env:\CARAPACE_EXCLUDES
    # }

    #endregion
 
    #region Add custom made files and strings for processing
    if (Get-Module -Name 'git-completion' -ListAvailable) {
        $gitCompletion = {
$env:GIT_COMPLETION_IGNORE_CASE = '1'
Register-ArgumentCompleter -CommandName 'git', 'git.exe' -Native -ScriptBlock {
    param($wordToComplete, $CommandAst, $CursorPosition)
    Complete-Git -CommandAst $CommandAst -CursorPosition $CursorPosition
}
        }
        $argCompFiles.Add( ( New-ArgCompleterObject -Script ($gitCompletion | Out-String) -Comment 'git Argument Completer' ) )
    }
    if (Get-Command fd -CommandType Application -ErrorAction Ignore) {
        $argCompFiles.Add( ( New-ArgCompleterObject -Script (fd --gen-completions powershell | Out-String) -Comment 'fd PSReadline Argument Completer') )
    }
    if (Get-Command bat -CommandType Application -ErrorAction Ignore) {
        # --completion wasn't added until around 0.26.1
        bat --version |
            ForEach-Object -Process {
                [version]($_ -split ' ')[1]
            } |
            Where-Object -FilterScript { $_ -ge [version]'0.26.1' } |
            ForEach-Object -Process {
                $argCompFiles.Add( ( New-ArgCompleterObject -Script (bat --completion ps1 | Out-String) -Comment 'bat PSReadline Argument Completer' ) )
            }
    }
    if (Get-Command rg -CommandType Application -ErrorAction Ignore) {
        $argCompFiles.Add( ( New-ArgCompleterObject -Script (rg --generate complete-powershell | Out-String) -Comment 'ripgrep (rg) PSReadline Argument Completer' ) )
    }
    if (Get-Command gh -CommandType Application -ErrorAction Ignore) {
        $argCompFiles.Add( ( New-ArgCompleterObject -Script (gh completion --shell powershell | Out-String) -Comment 'gh GitHub.com Prompt Completions' ) )
    }
    if (Get-Command chezmoi -CommandType Application -ErrorAction Ignore) {
        $argCompFiles.Add( ( New-ArgCompleterObject -Script (chezmoi completion powershell | Out-String) -Comment 'chezmoi dotfile management Prompt Completions' ) )
    }
    if (Get-Command glow -CommandType Application -ErrorAction Ignore) {
        $argCompFiles.Add( ( New-ArgCompleterObject -Script (glow completion powershell | Out-String) -Comment 'glow Markdown Viewer Prompt Completions' ) )
    }
    if (Get-Command bb -CommandType Application -ErrorAction Ignore) {
        $argCompFiles.Add( ( New-ArgCompleterObject -Script (bb completion powershell | Out-String) -Comment 'bb Bitbucket Prompt Completions' ) ) 
    }
    if (Get-Command bkt -CommandType Application -ErrorAction Ignore) {
        $argCompFiles.Add( ( New-ArgCompleterObject -Script (bkt completion powershell | Out-String) -Comment 'bkt Bitbucket Prompt Completions' ) ) 
    }
    if (Get-Command ov -CommandType Application -ErrorAction Ignore) {
        $argCompFiles.Add( ( New-ArgCompleterObject -Script (ov --completion powershell | Out-String) -Comment 'ov Pager Prompt Completions' ) ) 
    }
    if (Get-Command zellij -CommandType Application -ErrorAction Ignore) {
        $argCompFiles.Add( ( New-ArgCompleterObject -Script (zellij setup --generate-completion powershell | Out-String) -Comment 'Zellij Terminal Multiplexor Prompt Completions' ) ) 
    }
    if (Get-Command codex -CommandType Application -ErrorAction Ignore) {
        $argCompFiles.Add( ( New-ArgCompleterObject -Script (codex completion powershell | Out-String) -Comment 'codex Prompt Completions' ) ) 
    }
    if (Get-Command docker -CommandType Application -ErrorAction Ignore) {
        $argCompFiles.Add( ( New-ArgCompleterObject -Script (docker completion powershell | Out-String) -Comment 'docker Completions' ) ) 
    }
    if (Get-Command uv -CommandType Application -ErrorAction Ignore) {
        $argCompFiles.Add( ( New-ArgCompleterObject -Script (uv generate-shell-completion powershell | Out-String) -Comment 'uv Python Completions' ) ) 
    }
    if (Get-Command snow -CommandType Application -ErrorAction Ignore) {
        # `snow` outputs noisy notification to stdOut/stdErr
        $env:SNOWFLAKE_CLI_IGNORE_NEW_VERSION_WARNING = $true
        # Completion is non-standard and includes an `ipmo` of psrl and psrl set option which is first two lines.
        # Also completion doesn't include `snow.exe` in the register command
        # Completions derived from current running shell as well
        # Consider writing hard coded custom one and maybe comparing later?
        $argCompFiles.Add( ( New-ArgCompleterObject -Script (snow --show-completion | Select-Object -Skip 2 | Out-String) -Comment 'snow Snowflake Completions' ) ) 
        Remove-Item -Path Env:\SNOWFLAKE_CLI_IGNORE_NEW_VERSION_WARNING
    }
    if (Get-Command dotnet -CommandType Application -ErrorAction Ignore) {
        $env:DOTNET_NOLOGO = 'true' # Avoid welcome message on first run. Confusing output from chezmoi
        # `dotnet` command can exist from an install of the runtime without the sdk and `completions` sub command doesn't exist
        $dotnetCompletionScript = dotnet completions script pwsh 2>&1
        if ($LASTEXITCODE -eq 0) {
            $argCompFiles.Add( ( New-ArgCompleterObject -Script ( $dotnetCompletionScript | Out-String ) -Comment 'dotnet Prompt Completions' ) )
        }
        Remove-Item -Path Env:\DOTNET_NOLOGO
    }

    # Any custom hand written completers add to argcompleter.ps1
    #endregion

    #region output argcompleter script
    $newLine = [System.Environment]::NewLine
    [System.Management.Automation.Language.Token[]]$tkns = $null
    [System.Management.Automation.Language.ParseError[]]$err = $null
    foreach ($ac in $argCompFiles) {
        $ast = [System.Management.Automation.Language.Parser]::ParseInput( $ac.Script, [ref]$tkns, [ref]$err )
        if ($err) {
            Write-Information -MessageData $err -Tags 'ParserError'
            Write-Error "[$($ac.Comment)] $($err.Message) Start Line $($err.Extent.StartLineNumber) and Start Column $($err.Extent.StartColumnNumber)."
            continue
        }
        if ($ast.BeginBlock -or $ast.CleanBlock -or $ast.DynamicParamBlock -or $ast.ProcessBlock -or $ast.ParamBlock -or $ast.ScriptRequirements) {
            Write-Error -Message "[$($ac.Comment)] Ast in a form that isn't expected and includes more code blocks than only End Block. Continuing to next item."
            continue
        }
        Write-Information -MessageData $ast -Tags Ast
 
        "$($ac.Comment)$newLine$($ast.EndBlock.Extent.Text)$newLine#endregion$newLine"
    }
    #endregion
}
