# Copyright: (c) 2026, Jordan Borean (@jborean93) <jborean93@gmail.com>
# MIT License (see LICENSE or https://opensource.org/licenses/MIT)
function Install-PowerShell7
{
    [CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
    param (
        [Parameter(Mandatory)]
        [string]
        $Version,

        [Parameter()]
        [switch]
        $Force
    )

    if ( $IsLinux -or $IsMacOS ) {
        throw [NotSupportedException]'Non-Windows not supported.'
    }
    $user = [Security.Principal.WindowsIdentity]::GetCurrent();
    $isAdmin = (New-Object Security.Principal.WindowsPrincipal $user).IsInRole([Security.Principal.WindowsBuiltinRole]::Administrator)
    if (-not $isAdmin){
        throw [InvalidOperationException]'Must run as admin.'
    }

    $archSb = { [System.Runtime.InteropServices.RuntimeInformation]::ProcessArchitecture }
    $arch = & $archSb
    # `PSReadline` around `2.0.0` has weird interplay with `mscorlib`. `ProcessArchitecture` is `$null` and missing
    # Need to start a child process without loading `PSReadline` to get the architecture
    if ($null -eq $arch) {
        $currentProcessPath = ( Get-Process -Id $PID ).Path
        $arch = & $currentProcessPath -NoProfile -NonInteractive -Command $archSb
    }
    $arch = $arch.ToString().ToLowerInvariant()
    $releasePath = "PowerShell-$Version-win-$arch.zip"
    $downloadUrl = "https://github.com/PowerShell/PowerShell/releases/download/v$Version/$releasePath"
    $tmpDir = Join-Path ( [IO.Path]::GetTempPath() ) ( [Guid]::NewGuid() )
    $envKey = $null

    try {
        $targetDir = Join-Path $env:ProgramFiles 'PowerShell' | Join-Path -ChildPath $Version
        if (Test-Path -LiteralPath $targetDir) {
            Write-Host "PowerShell $Version is already present at '$targetDir'" -ForegroundColor Cyan
        }
        else {
            Write-Host "Downloading PowerShell $Version to '$targetDir'" -ForegroundColor Cyan

            New-Item -Path $tmpDir -ItemType Directory -ErrorAction Stop | Out-Null
            $downloadArchive = Join-Path $tmpDir $releasePath
            & {
                $ProgressPreference = 'Ignore'
                Invoke-WebRequest -UseBasicParsing -Uri $downloadUrl -OutFile $downloadArchive -ErrorAction Stop

                New-Item -Path $targetDir -ItemType Directory -ErrorAction Stop | Out-Null
                Expand-Archive -LiteralPath $downloadArchive -DestinationPath $targetDir -ErrorAction Stop
            }
        }

        $linkSource = Join-Path $env:ProgramFiles "PowerShell" | Join-Path -ChildPath "7"
        $linkDetails = Get-Item -LiteralPath $linkSource -ErrorAction Ignore
        $createLink = $null -eq $linkDetails

        if ($linkDetails) {
            # In `powershell.exe` `.Target` is a collection
            if ($null -eq $linkDetails.Target -or $linkDetails.Target.Count -eq 0) {
                if ($Force -or $PSCmdlet.ShouldProcess($linkSource, "Remove existing PowerShell install")) {
                    # TODO: Check for running `pwsh.exe` or maybe the files in the directory being locked before hand. On first install with the linking, need to use `powershell.exe`
                    Write-Host "Removing existing PowerShell 7 install at '$linkSource'" -ForegroundColor Cyan
                    Remove-Item -LiteralPath $linkDetails -Force -Recurse -ErrorAction Stop
                    $createLink = $true
                }
                else {
                    Write-Warning 'Failed to change existing PowerShell 7 target to new version. It is required to removed the previous install.'
                    return
                }
            }
            elseif ($linkDetails.Target -ne $Version) {
                Write-Host "Removing existing symlink '$linkSource' -> '$($linkDetails.Target)'" -ForegroundColor Cyan
                # 5.1 has a bug in `Remove-Item` for symbolic links
                $linkDetails.Delete()
                $createLink = $true
            }
        }

        if ($createLink) {
            Write-Host "Setting up symlink '$linkSource' -> $Version" -ForegroundColor Cyan
            if ($PSVersionTable.PSVersion -lt '6.0') {
                # WinPS cannot set a relative symlink target, it tries to resolve
                # it from the current location when we want the actual symlink to
                # be relative.
                $mklinkCmd = 'mklink /D "{0}" {1}' -f $linkSource, $Version
                $res = cmd.exe /c $mklinkCmd 2>&1 | ForEach-Object ToString
                if ($LASTEXITCODE) {
                    throw "Failed to create relative symbolic link`n$res"
                }
            }
            else {
                New-Item -Path $linkSource -ItemType SymbolicLink -Target $Version -ErrorAction Stop | Out-Null
            }
        }

        $newValue = '%ProgramFiles%\PowerShell\7'
        $envKeyPath = 'SYSTEM\CurrentControlSet\Control\Session Manager\Environment'
        $envKey = [Microsoft.Win32.Registry]::LocalMachine.OpenSubKey($envKeyPath, $true)
        $existingType = $envKey.GetValueKind('PATH')
        $existingPath = $envKey.GetValue('PATH', $null, 'DoNotExpandEnvironmentNames')
        $existingSplit = $existingPath -split ([IO.Path]::PathSeparator)
        Write-Verbose -Message "Existing PATH: Type $existingType, Value [$existingPath]"

        $updateValue = $false
        if ($existingType -eq 'ExpandString') {
            $updateValue = $newValue -notin $existingSplit
        }
        else {
            # If not using an REG_EXPAND_SZ we always overwrite with the env
            # var placeholder.
            $updateValue = $true
        }

        if ($updateValue) {
            Write-Host "Updating PATH to include '$newValue'" -ForegroundColor Cyan
            $envKey.SetValue(
                'PATH',
                "${newValue}$([Path]::PathSeparator)$existingPath",
                'ExpandString')
        }

        # FUTURE: Add switches for the following:
        #   Register ETW Manifest
        #   Enable-PSRemoting and copying plugin
        #   Register for WU (may not be possible without MSI though)
        #   Disable telemtetry or other startup env vars
    }
    catch {
        Write-Error -ErrorRecord $_
        return
    }
    finally {
        if ($envKey) {
            $envKey.Dispose()
        }
        if (Test-Path -LiteralPath $tmpDir) {
            Remove-Item -LiteralPath $tmpDir -Force -Recurse
        }
    }
}

