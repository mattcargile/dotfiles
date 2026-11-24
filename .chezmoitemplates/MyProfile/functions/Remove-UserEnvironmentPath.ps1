function Remove-UserEnvironmentPath {
    [CmdletBinding(SupportsShouldProcess)]
    param(
        [Parameter(Mandatory, ValueFromPipeline, ValueFromPipelineByPropertyName)]
        [Alias('PSPath')]
        [string[]]
        $Path
    )
    
    process {
        $pathSep = [System.IO.Path]::PathSeparator
        $envKeyPropPath = Get-UserEnvironmentPath
        $envKeyPropPathList = [System.Collections.Generic.List[string]]@($envKeyPropPath -split $pathSep)
        $envKeyPropPathListStartingCount = $envKeyPropPathList.Count
        foreach ($currentPath in $Path) {
            if ($currentPath -match '"') {
                Write-Error -Exception ( [InvalidOperationException]"There is a double quote in the path, $Path. Something weird is going on with the path. Maybe there is embedded spacing or embedded semicolons." )
                continue
            }
            if ($currentPath -match ';') {
                Write-Error -Exception ( [InvalidOperationException]"There is a semicolon in the path, $Path, to sync. This could cause issues. Hopefully no embedded semicolons are used?" )
                continue
            }
            try {
                $currentExpandedValue = [Environment]::ExpandEnvironmentVariables($currentPath)
                $currentPathResolved = Resolve-Path -LiteralPath $currentExpandedValue -ErrorAction Stop
            }
            catch {
                Write-Error -ErrorRecord $_
                continue
            }
            if ($currentPathResolved.Provider.Name -ne 'FileSystem') {
                Write-Error -Exception ( [InvalidOperationException]"Only supports filesystem providers. Provided $($currentPathResolved.Provider).")
                continue
            }
            if ($envKeyPropPathList -contains $currentPath) {
                Write-Verbose "Removing $currentPath from temp Path variable."
                $envKeyPropPathList.Remove($currentPath) | Out-Null
            }
            if ( $envKeyPropPathList -contains $currentExpandedValue) {
                Write-Verbose "Removing $currentExpandedValue from temp Path variable."
                $envKeyPropPathList.Remove($currentExpandedValue) | Out-Null
            }
        }
    }
    end {
        if ($envKeyPropPathList.Count -ne $envKeyPropPathListStartingCount) {
            # Changing Path in the Windows UI adds a trailing semicolon
            $envKeyPropPathChanged = ( $envKeyPropPathList | Where-Object {$_ -ne ''}) -join $pathSep
            if ($PSCmdlet.ShouldProcess('HKCU:\Environment', "Setting Path to $envKeyPropPathChanged")) {
                if (-not ( Get-Module -Name ctypes -ListAvailable) ) {
                    Write-Error "Cannot update path and Send Environment Message without ctypes module. Cancelling path update"
                    return
                }
                Set-ItemProperty -Path 'HKCU:\Environment' -Name Path -Value $envKeyPropPathChanged -Type ExpandString
                $usr = New-CtypesLib -Name user32.dll
                $res = [UIntPtr]::Zero # Purposefully ignoring this output as information on return data isn't readily available
                $out = $usr.CharSet('Unicode').SetLastError().SendMessageTimeout(
                    [IntPtr]0xFFFF <# HWND_BROADCAST #>,
                    0x1A <# WM_SETTINGSCHANGE #>,
                    $null,
                    'Environment',
                    2 <# SMTO_ABORTIFHUNG #>,
                    5000,
                    [ref]$res
                )
                if ($out -eq 0) {
                    Write-Error -Exception ( [InvalidOperationException]'Failed to send message to all windows for environment. There may be a hung window.' )
                    return
                }
            }
        }
    }
}

