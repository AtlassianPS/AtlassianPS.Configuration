function Add-ServerConfiguration {
    # .ExternalHelp ..\AtlassianPS.Configuration-help.xml
    [CmdletBinding( ConfirmImpact = 'Low', SupportsShouldProcess = $true )]
    [OutputType( [void] )]
    param(
        [Parameter( Mandatory, ValueFromPipeline, ValueFromPipelineByPropertyName )]
        [Alias('Url', 'Address')]
        [AtlassianPS.EndpointTransformation()]
        [Uri]
        $Uri,

        [Parameter( ValueFromPipelineByPropertyName )]
        [ValidateNotNullOrEmpty()]
        [Alias('ServerName', 'Alias')]
        [String]
        $Name,

        [Parameter( Mandatory, ValueFromPipelineByPropertyName )]
        [AtlassianPS.ServerType]
        $Type,

        [Parameter( ValueFromPipelineByPropertyName )]
        [AtlassianPS.HeadersTransformation()]
        [Hashtable]
        $Headers
    )

    begin {
        Write-Verbose "Function started"

        $serverList = [System.Collections.Generic.List[AtlassianPS.ServerData]]::new()
        foreach ($server in @(Get-ServerConfiguration)) {
            $serverList.Add($server)
        }

        $configurationChanged = $false
        $overrideUri = $PSBoundParameters.ContainsKey('Uri') -and -not $PSBoundParameters.ContainsKey('Headers')
    }

    process {
        Write-DebugMessage "ParameterSetName: $($PsCmdlet.ParameterSetName)"
        Write-DebugMessage -BoundParameters $PSBoundParameters

        $entryName = if ($PSBoundParameters.ContainsKey('Name')) { $Name } else { $Uri.Authority }

        if ($serverList | Where-Object Name -eq $entryName) {
            $writeErrorSplat = @{
                ExceptionType = "System.ApplicationException"
                Message       = "An entry with name [$entryName] already exists"
                ErrorId       = "AtlassianPS.ServerData.EntryExists"
                Category      = "InvalidData"
                TargetObject  = $entryName
            }
            WriteError @writeErrorSplat
        }
        elseif ($PSCmdlet.ShouldProcess($entryName, "Add server configuration")) {
            if (-not ($index = ($serverList.Id | Measure-Object -Maximum).Maximum)) {
                $index = 0
            }
            $index++

            # A URI override must not copy a piped profile's headers to a different server.
            $profileHeaders = $Headers
            if ($overrideUri -and $Headers.PSBase.Count) {
                [Uri]$sourceUri = $null
                if (-not [Uri]::TryCreate([String]$_.Uri, [UriKind]::Absolute, [ref]$sourceUri) -or
                    $sourceUri.GetLeftPart('Authority') -ne $Uri.GetLeftPart('Authority')
                ) {
                    $profileHeaders = @{}
                }
            }

            $config = [AtlassianPS.ServerData]@{
                Id      = $index
                Name    = $entryName
                Uri     = ([Uri]($Uri.AbsoluteUri -replace "\/$", ""))
                Type    = $Type
                Headers = $profileHeaders
                # IsCloudServer = (Test-ServerIsCloud -Type $Type -Uri $Uri -Headers $Headers -ErrorAction Stop -verbose)
            }

            Write-Verbose "Adding server #$($index): [$($config.Name)]"
            Write-DebugMessage "Adding server `$config: $($config.Name) @ index $index" -BreakPoint
            $serverList.Add($config)
            $configurationChanged = $true
        }
    }

    end {
        if ($configurationChanged) {
            Write-DebugMessage "Persisting ServerList"
            # The try makes every export error terminating, so a failed save never publishes the staged list.
            try {
                Save-Configuration -ServerList $serverList
            }
            catch {
                ThrowError -ErrorRecord $_
            }
            $script:Configuration["ServerList"] = $serverList
        }

        Write-Verbose "Function ended"
    }
}
