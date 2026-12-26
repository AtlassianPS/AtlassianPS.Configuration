function Save-Configuration {
    <#
    .SYNOPSIS
        Saves configuration with nonsecret copies of server profiles.

    .DESCRIPTION
        Writes the current configuration to the settings file of the Enterprise scope.
        Saves copies of the ServerList entries without URI user information, queries and fragments.
        Custom headers are saved as they are; ServerData already rejects the ones that carry credentials.
        Live server objects keep their original URIs.
        Export failures terminate the operation.

    .PARAMETER ServerList
        Server profiles to save in place of the live ServerList.
        Callers publish the list only after the save succeeds, so a failed save leaves the live configuration unchanged.

    .EXAMPLE
        Save-Configuration

        Persists the current settings without secrets embedded in server URIs.

    .EXAMPLE
        Save-Configuration -ServerList $stagedServers

        Persists the current settings with the staged server profiles.

    .OUTPUTS
        None.
    #>
    [CmdletBinding()]
    param(
        [AllowEmptyCollection()]
        [AtlassianPS.ServerData[]]
        $ServerList
    )

    begin {
        Write-Verbose "Function started"

        $configuration = Get-Configuration -AsHashtable
        $export = @{}
        foreach ($key in $configuration.Keys) {
            $export[$key] = $configuration[$key]
        }
        if ($PSBoundParameters.ContainsKey('ServerList')) {
            $export["ServerList"] = $ServerList
        }

        $savedServers = [System.Collections.Generic.List[AtlassianPS.ServerData]]::new()
        foreach ($server in @($export["ServerList"])) {
            if (-not $server) { continue }

            $profile = [AtlassianPS.ServerData]@{
                Id      = $server.Id
                Name    = $server.Name
                Uri     = Remove-UriSecret -Uri $server.Uri
                Type    = $server.Type
                Headers = $server.Headers
            }
            $savedServers.Add($profile)
        }
        $export["ServerList"] = $savedServers

        $path = Get-ConfigurationPath -Scope Enterprise
        # The calling command has already asked for confirmation.
        $null = New-Item -Path (Split-Path $path) -ItemType Directory -Force -Confirm:$false -ErrorAction Stop
        Set-Content -LiteralPath $path -Value (ConvertTo-ConfigurationText -InputObject $export) -Encoding UTF8 -Confirm:$false -ErrorAction Stop

        Write-Verbose "Function ended"
    }
}
