function Set-ServerConfiguration {
    # .ExternalHelp ..\AtlassianPS.Configuration-help.xml
    [CmdletBinding( ConfirmImpact = 'Low', SupportsShouldProcess = $true )]
    [OutputType( [void] )]
    param(
        [Parameter( Mandatory, ValueFromPipeline, ValueFromPipelineByPropertyName )]
        [ValidateRange(1, [UInt32]::MaxValue)]
        [UInt32]
        $Id,

        [Parameter()]
        [ValidateNotNullOrEmpty()]
        [Alias('Url', 'Address')]
        [AtlassianPS.EndpointTransformation()]
        [Uri]
        $Uri,

        [Parameter()]
        [ValidateNotNullOrEmpty()]
        [Alias('ServerName', 'Alias')]
        [String]
        $Name = $Uri.Authority,

        [Parameter()]
        [ValidateNotNullOrEmpty()]
        [AtlassianPS.ServerType]
        $Type,

        [Parameter()]
        [AtlassianPS.HeadersTransformation()]
        [Hashtable]
        $Headers
    )

    begin {
        Write-Verbose "Function started"

        $parametersToIgnore = @(
            'Id'
            'Verbose'
            'Debug'
            'ErrorAction'
            'WarningAction'
            'InformationAction'
            'ErrorVariable'
            'WarningVariable'
            'InformationVariable'
            'OutVariable'
            'OutBuffer'
            'PipelineVariable'
            'WhatIf'
            'Confirm'
        )
        $configurationChanged = $false

        # Changes go to copies until the save succeeds, so a failed save leaves the live profiles untouched.
        $serverList = [System.Collections.Generic.List[AtlassianPS.ServerData]]::new()
        foreach ($server in @(Get-ServerConfiguration)) {
            $serverList.Add([AtlassianPS.ServerData]@{
                    Id      = $server.Id
                    Name    = $server.Name
                    Uri     = $server.Uri
                    Type    = $server.Type
                    Headers = $server.Headers
                })
        }
    }

    process {
        Write-DebugMessage "ParameterSetName: $($PsCmdlet.ParameterSetName)"
        Write-DebugMessage -BoundParameters $PSBoundParameters

        $serverEntry = $serverList | Where-Object { $_.Id -eq $Id }
        if ($serverEntry) {
            if ($PSBoundParameters.ContainsKey('Name') -and ($serverList | Where-Object { $_.Id -ne $Id -and $_.Name -eq $Name })) {
                $writeErrorSplat = @{
                    ExceptionType = "System.ApplicationException"
                    Message       = "An entry with name [$Name] already exists"
                    ErrorId       = "AtlassianPS.ServerData.EntryExists"
                    Category      = "InvalidData"
                    TargetObject  = $Name
                }
                WriteError @writeErrorSplat
                return
            }

            if ($PSCmdlet.ShouldProcess("#$Id ($($serverEntry.Name))", "Update server configuration")) {
                # Saved headers were meant for the previous server and must not follow the profile to another one.
                if ($PSBoundParameters.ContainsKey('Uri') -and -not $PSBoundParameters.ContainsKey('Headers') -and
                    $serverEntry.Headers.PSBase.Count -and
                    [Uri]::Compare($serverEntry.Uri, $Uri, 'SchemeAndServer', 'UriEscaped', 'OrdinalIgnoreCase')) {
                    Write-Verbose "Clearing the headers of entry #$Id because its server changed"

                    $serverEntry.Headers = @{}
                }

                foreach ($property in ($PSBoundParameters.Keys | Where-Object { $_ -notin $parametersToIgnore } )) {
                    Write-Verbose "Changing [$property] of entry #$Id"

                    $serverEntry.$property = Get-Variable $property -ValueOnly
                    $configurationChanged = $true
                }
            }
        }
        else {
            $writeErrorSplat = @{
                ExceptionType = "System.ApplicationException"
                Message       = "No entry could be found at index $Id"
                ErrorId       = "AtlassianPS.ServerData.NoEntryExists"
                Category      = "InvalidData"
                TargetObject  = $Id
            }
            WriteError @writeErrorSplat
        }
    }

    end {
        if ($configurationChanged) {
            # The try makes every export error terminating, so a failed save never publishes the staged changes.
            try {
                Save-Configuration -ServerList $serverList
            }
            catch {
                ThrowError -ErrorRecord $_
            }

            # Updating the live profiles in place keeps the objects that callers hold in step with the saved file.
            foreach ($server in @(Get-ServerConfiguration)) {
                $savedServer = $serverList | Where-Object { $_.Id -eq $server.Id }
                $server.Name = $savedServer.Name
                $server.Uri = $savedServer.Uri
                $server.Type = $savedServer.Type
                $server.Headers = $savedServer.Headers
            }
        }

        Write-Verbose "Function ended"
    }
}
