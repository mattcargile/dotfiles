function Get-ComedyShow {
    [CmdletBinding()]
    [Alias('gcmdy')]
    param (
    )
    begin {
        filter Select-AtgTicket {
            [CmdletBinding()]
            param (
                [Parameter(Mandatory, ValueFromPipeline)]
                [object]
                $HtmlNode,
                [Parameter(Mandatory)]
                [string]
                $NameReplaceRegex
            )

            $selSplat = @{
                Property = @(
                    @{
                        Name = 'Name'
                        Expression = { ( $_.name | ConvertFrom-HtmlEntity ) -replace $NameReplaceRegex }
                    }
                    @{
                        Name = 'StartDate'
                        Expression = { $_.startDate.ToLocalTime() }
                    }
                    @{
                        Name = 'Location'
                        Expression = { $_.location.name }
                    }
                )
            }
            $HtmlNode |
                Select-HtmlNode -Tag div -AttributeName 'class' -AttributeValue 'MuiCardContent-root' -StartsWith |
                Select-HtmlNode -Tag a -Single |
                Select-HtmlAttributeValue -AttributeName 'href' -DefaultValue '<EMPTY>' |
                ForEach-Object -Process {
                    # atgtickets threw a 400 level too many requests error
                    Start-Sleep -Seconds 1
                    $currentJson = ConvertFrom-HtmlJsonLd -Url "https://us.atgtickets.com$_" |
                        Where-Object Type -eq 'TheaterEvent' |
                        ForEach-Object -MemberName RawJson |
                        ConvertFrom-Json
                    if ($currentJson.subEvent) {
                        $currentJson.subEvent
                    }
                    else {
                        $currentJson # Events may not have multiple dates
                    }
                } |
                Select-Object @selSplat
        }
    }

    process {
        # \u2014 is em-dash —
        $nameReplace = '(\s?\(.*\)\s?.*)|(\s[aA]t\s.*$)|(\sLive\s[iI]n\s.*$)|(:.*$)|(\s[-\u2014]\s.*)|(\sLive[!\s]?.*$)'

        ConvertFrom-HtmlJsonLd -Url https://laughlife.standuptix.com |
            Where-Object Type -eq ComedyEvent |
            ForEach-Object -MemberName RawJson |
            ConvertFrom-Json |
            Where-Object name -notma 'stoned vs\.? drunk|stoned vs\.? stoned|roast battle league|comedy teabag|work the crowd|anger management: comedy meets|certified killers comedy showcase|gun control: comedy show|Comedy At The ''Funk|couples therapy' |
            # Laugh Life may cross post other venues
            Where-Object {$_.location.name -notin @( 'The Joy Theater', 'Civic Theatre' )} |
            Select-Object @{n='Name'; e={$_.name -replace $nameReplace}},
                @{n='StartDate'; e={$_.startdate}},
                @{n='Location'; e={$_.location.name}}

        ConvertFrom-HtmlJsonLd -Url https://lafayettecomedy.com |
            Where-Object Type -eq ComedyEvent |
            ForEach-Object -MemberName RawJson |
            ConvertFrom-Json |
            Where-Object name -notma 'stoned vs\.? drunk|stoned vs\.? stoned|roast battle league|glitz & giggles|bun intended \- a standup comedy show|hair of the dog comedy night|cereal killers|we''re dying down here podcast|best of the fest|between 2 poles' |
            Select-Object @{n='Name'; e={$_.name -replace $nameReplace}},
                @{n='StartDate'; e={$_.startdate}},
                @{n='Location'; e={$_.location.name}}

        # Sports Drink
        Invoke-RestMethod -Uri https://punchup.live/api/v2/public/venues/grouped-shows?venuePageId=b6683048-6c02-4346-84d2-478604444588 |
            ForEach-Object -MemberName data |
            ForEach-Object -Process {
                if ($_.type -eq 'group') {
                    $_.group.shows
                }
                elseif ($_.type -eq 'single') {
                    $_.show
                }
                else {
                    Write-Warning "Did not find expected type group or single. Returned $($_.type)."
                }
            } |
            # Not every non-community or non-showcase show has a `show_comedians` so we have to parse and filter on the title
            Where-Object -FilterScript { $_.title -notmatch 'open gym|film_pod|moral panic|community night|spoonful of sugar|tropical trivia|new orleans spelling bee|Ted & Kev|Karaoke Night|no br lft|thank you for your purchase|bing-oh|track limits|Show To Be Announced|burn this records|black girl giggles|Trust Me I''m A Professional|christmas comedy show|joke beats' } |
            Select-Object -Property @{
                Name = 'Name'
                Expression = {
                    if ($_.show_comedians) {
                        $_.show_comedians.display_name -join ' & '
                    }
                    else {
                        $_.title -replace $nameReplace
                    }
                }
            },
            @{
                Name = 'StartDate'
                Expression = {
                    $_.datetime
                }
            },
            @{
                Name = 'Location'
                Expression = {
                    'Sports Drink'
                }
            }

        # The Orange Violet
        Invoke-RestMethod -Uri https://punchup.live/api/v2/public/venues/grouped-shows?venuePageId=956857e7-9bb2-4c7f-8e99-76f1ba548d51 |
            ForEach-Object -MemberName data |
            ForEach-Object -Process {
                if ($_.type -eq 'group') {
                    $_.group.shows
                }
                elseif ($_.type -eq 'single') {
                    $_.show
                }
                else {
                    Write-Warning "Did not find expected type group or single. Returned $($_.type)."
                }
            } |
            Select-Object -Property @{
                Name = 'Name'
                Expression = {
                    if ($_.show_comedians) {
                        $_.show_comedians.display_name -join ' & '
                    }
                    else {
                        $_.title -replace $nameReplace
                    }
                }
            },
            @{
                Name = 'StartDate'
                Expression = {
                    $_.datetime
                }
            },
            @{
                Name = 'Location'
                Expression = {
                    'The Orange Violet'
                }
            }

        PSParseHTML\ConvertFrom-HTML -Url https://us.atgtickets.com/venues/saenger-theatre/whats-on/us/comedy?sort=newest-onsale |
            Select-AtgTicket -NameReplaceRegex $nameReplace

        PSParseHTML\ConvertFrom-HTML -Url https://us.atgtickets.com/venues/mahalia-jackson-theater/whats-on/us/comedy?sort=newest-onsale |
            Select-AtgTicket -NameReplaceRegex $nameReplace

        $joyInterSelSplat = @{
            Property = @(
                @{
                    Name = 'Name'
                    Expression = {
                        ($_ | Select-HtmlNode -Tag a | Select-HtmlInnerText -DeEntitize) -replace $nameReplace
                    }
                }
                @{
                    Name = 'EventDetailHtmlObject'
                    Expression = {
                        $currentEvtDtlUri = $_ | Select-HtmlNode -Tag a | Select-HtmlAttributeValue -AttributeName 'href' -DefaultValue '<EMPTY>' 
                        # Rest method calls fail if running too fast
                        Start-Sleep -Milliseconds 100
                        Invoke-RestMethod -Uri $currentEvtDtlUri | PSParseHTML\ConvertFrom-HTML
                    }
                }
            )
        }
        $joySelSplat = @{
            Property = @(
                @{
                    Name = 'Name'
                    # Below relies on `-PipeVariable` in main `Invoke-RestMethod` call chain
                    Expression = { $currentMainItem.Name }
                }
                @{
                    Name = 'StartDate'
                    Expression = {
                        # Format is _hopefully_ `dddd MMMM dd` or 'Friday February 19'
                        $currentEvtDateInnerText = $_ |
                            Select-HtmlNode -Tag span -AttributeName 'class' -AttributeValue 'tw-event-date' |
                            Select-HtmlInnerText -DeEntitize
                        [int]$currentYear = Get-Date -Format 'yyyy'
                        $currentDateZeroTime = Get-Date -Hour 0 -Minute 0 -Second 0
                        $nextYear = $currentYear + 1
                        $currentEvtDateCurrentYear = "$currentEvtDateInnerText $currentYear"
                        $currentEvtDateNextYear = "$currentEvtDateInnerText $nextYear"
                        $outCurrentEvtDateCurrentYear = Get-Date
                        $isParsedCurrentEvtDateCurrentYear = [datetime]::TryParse($currentEvtDateCurrentYear, [ref]$outCurrentEvtDateCurrentYear)
                        $outCurrentEvtDateNextYear = Get-Date
                        $isParsedCurrentEvtDateNextYear = [datetime]::TryParse($currentEvtDateNextYear, [ref]$outCurrentEvtDateNextYear)
                        if ($isParsedCurrentEvtDateCurrentYear -and $outCurrentEvtDateCurrentYear -ge $currentDateZeroTime) {
                            $currentEvtDate = $outCurrentEvtDateCurrentYear
                        }
                        if ($isParsedCurrentEvtDateNextYear -and $outCurrentEvtDateNextYear -ge $currentDateZeroTime) {
                            $currentEvtDate = $outCurrentEvtDateNextYear
                        }
                        $currentEvtTimeString = $_ |
                            Select-HtmlNode -Tag span -AttributeName 'class' -AttributeValue 'tw-event-time' |
                            Select-HtmlInnerText -DeEntitize
                        if ($currentEvtTimeString -match '[0-9]{1,2}:[0-9]{2}\s?([pP]|[aA])[mM]') {
                            $currentEvtStartTimeOfDay = [datetime]::Parse($Matches[0]).TimeOfDay
                        }
                        $currentEvtDate.Add($currentEvtStartTimeOfDay)
                    }
                }
                @{
                    Name = 'Location'
                    Expression = {'The Joy Theater'}
                }
            )
        }
        # 403 error when using `ConvertFrom-HTML` directly
        # Suspect issue is null user agent used by `ConvertFrom-HTML -Url`
        Invoke-RestMethod -Uri https://thejoytheater.com/shows/ |
            PSParseHTML\ConvertFrom-HTML |
            Select-HtmlNode -Tag div -AttributeName 'class' -AttributeValue 'seven columns' |
            Select-Object @joyInterSelSplat -PipelineVariable 'currentMainItem' |
            ForEach-Object -MemberName 'EventDetailHtmlObject' |
            Where-Object { $currentMainItem.Name -notmatch 'bingo loco' } |
            Where-Object {
                $_ |
                    Select-HtmlNode -Tag p -AttributeName 'class' -AttributeValue 'tw-description-info' |
                    Select-HtmlInnerText -DeEntitize |
                    Where-Object { $_ -match 'comedy|comic|comedian|comedienne' }
            } |
            Select-HtmlNode -Tag 'ul' -AttributeName 'class' -AttributeValue 'tw-date-time' |
            Select-Object @joySelSplat

        # civicnola.com has some of fingerprinting related to TLS state. Upping to HTTP/2 "fixes" the initial error.
        # curl doesn't appear to have this issue on http versions. User agent doesn't immediately fix the issue either. 
        # Using `$env:DOTNET_SYSTEM_NET_SECURITY_DISABLETLSRESUME` creates a scenario where connection never succeeds
        $civicComedyArchiveNameList = @( 
            Invoke-RestMethod 'https://civicnola.com/tm_genre/comedy' -HttpVersion 2.0 |
                PSParseHTML\ConvertFrom-HTML |
                Select-HtmlNode -Tag div -AttributeName 'class' -AttributeValue 'tw-name event-title' |
                Select-HtmlInnerText -DeEntitize
        ) -replace $nameReplace
        $civicIntermediateSelSplat = @{
            Property = @(
                @{
                    Name = 'Name'
                    Expression = {
                        ( $_ | Select-HtmlNode -Tag div -AttributeName 'class' -AttributeValue 'tw-name' | Select-HtmlNode -Tag a -Single | Select-HtmlInnerText -DeEntitize ) -replace $nameReplace
                    }
                }
                @{
                    Name = 'HtmlRowObjectList'
                    Expression = {
                        $_ |
                            Select-HtmlNode -Tag 'div' -AttributeName 'class' -AttributeValue 'row' |
                            Where-Object -FilterScript {
                                $_ | Select-HtmlNode -Tag 'div' -AttributeName 'class' -AttributeValue 'tw-date-time' -StartsWith
                            }
                    }
                }
            )
        }
        $civicSelSplat = @{
            Property = @(
                @{
                    Name = 'Name'
                    Expression = {
                        $civicBase.Name
                    }
                }
                @{
                    Name = 'StartDate'
                    Expression = {
                        $currentEvtDateInnerText = $_ | Select-HtmlNode -Tag span -AttributeName 'class' -AttributeValue 'tw-event-date' | Select-HtmlInnerText -DeEntitize
                        $currentEvtDate = [datetime]::Parse($currentEvtDateInnerText)
                        $currentEvtTimeOfDayInnerText = $_ | Select-HtmlNode -Tag span -AttributeName 'class' -AttributeValue 'tw-event-time' | Select-HtmlInnerText -DeEntitize
                        $currentEvtTimeOfDay = [datetime]::Parse($currentEvtTimeOfDayInnerText).TimeOfDay
                        $currentEvtDate.Add($currentEvtTimeOfDay)
                    }
                }
                @{
                    Name = 'Location'
                    Expression = {'Civic Theatre'}
                }
            )
        }
        Invoke-RestMethod 'https://civicnola.com/tm-venue/' -HttpVersion 2.0 |
            PSParseHTML\ConvertFrom-HTML |
            Select-HtmlNode -Tag div -AttributeName 'class' -AttributeValue 'tw-section' |
            Select-Object @civicIntermediateSelSplat |
            Where-Object Name -in $civicComedyArchiveNameList -PipelineVariable civicBase |
            ForEach-Object -MemberName HtmlRowObjectList |
            Select-Object @civicSelSplat

        $orpheumBody = @{
            'search_categories[]' = 'live-comedy'
            per_page = 15
            orderby = 'event_start_date'
            order = 'ASC'
            page = 1
        }
        $orpheumSelSplat = @{
            Property = @(
                @{
                    Name = 'Name'
                    Expression = {
                        ($_ | Select-HtmlNode -Tag h3 -AttributeName 'class' -AttributeValue 'wpem-heading-text' | Select-HtmlInnerText -DeEntitize) -replace $nameReplace
                    }
                }
                @{
                    Name = 'StartDate'
                    Expression = {
                        $currentEvtDateAndTimeString = (
                            $_ | Select-HtmlNode -Tag span -AttributeName 'class' -AttributeValue wpem-event-date-time-text | Select-HtmlInnerText -DeEntitize
                        ) -replace '\s{2,}', ' '
                        [datetime]::ParseExact( $currentEvtDateAndTimeString, 'dddd, MMMM d, yyyy @ hh:mm tt', $null)
                    }
                }
                @{
                    Name = 'Location'
                    Expression = {'Orpheum Theater'}
                }
            )
        }
        Invoke-RestMethod https://orpheumnola.com/em-ajax/get_listings/ -Method Post -Body $orpheumBody |
            ForEach-Object -MemberName html |
            PSParseHTML\ConvertFrom-HTML |
            Select-HtmlNode -Tag div -AttributeName 'class' -AttributeValue 'wpem-event-details' |
            Select-Object @orpheumSelSplat

        $filmoreSelSplat = @{
            Property = @(
                @{
                    Name = 'Name'
                    Expression = { $_.name -replace $nameReplace }
                }
                @{
                    Name = 'StartDate'
                    Expression = { $_.startDate }
                }
                @{
                    Name = 'Location'
                    Expression = { $_.location.name }
                }
            )
        }
        # Filmore uses Vercel Security Check and initial `Invoke-RestMethod` returns `js` with a browser check
        # Consider filtering on `Type` like other sites once a Comedy event shows up. Use `-Type` on `ConvertFrom-HtmlJsonLd'`
        Invoke-HtmlRendering -Url 'https://www.thefillmorenola.com/shows' -LoadState DomContentLoaded -ErrorAction Stop |
            ConvertFrom-HtmlJsonLd -ErrorAction Stop |
            ForEach-Object -MemberName RawJson |
            ConvertFrom-Json -ErrorAction Stop |
            Where-Object '@type' -ne 'MusicEvent' |
            Select-Object @filmoreSelSplat -ErrorAction Stop
    }
}

