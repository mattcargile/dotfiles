function Get-UserEnvironmentPath {
    [CmdletBinding()]
    param()

    end {
        $pathSep = [System.IO.Path]::PathSeparator
        try {
            $envKey = Get-Item -Path 'HKCU:\Environment'
            $envKey.GetValue( 'Path', $null, [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames )
        }
        catch {
            Write-Error -ErrorRecord $_
            return
        }
        finally {
            if ($envKey) {
                $envKey.Dispose()
            }
        }
    }
}

