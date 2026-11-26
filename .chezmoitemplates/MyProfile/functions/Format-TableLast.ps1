function Format-TableLast {
    [CmdletBinding()]
    [Alias('ftl')]
    param (
        [Parameter(Position = 0)]
        [Alias('pr')]
        [object[]]
        $Property,
        [Parameter()]
        [Alias('p', 'pa')]
        [switch]
        $Pager
    )

    begin {
        if ($global:PSDefaultParameterValues['Out-Default:OutVariable'] -ne '__') {
            throw 'Out-Default -OutVariable not set as __ in global scope'
        }
    }

    process {
        $formatSplat = @{
            Wrap = $true
            AutoSize = $true
        }
        if ($Property) {
            $formatSplat['Property'] = $Property
        }
        if ($Pager) {
            $global:__ | Format-Table @formatSplat | Out-Paging
        }
        else {
            $global:__ | Format-Table @formatSplat
        }
    }
}


