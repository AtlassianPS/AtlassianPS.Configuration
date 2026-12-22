function Save-Configuration {
    <#
    .SYNOPSIS
        Saves configuration with nonsecret copies of server profiles.

    .DESCRIPTION
        Exports the current configuration through the Configuration module.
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

        Import-MqcnAlias -Alias "ExportConfiguration" -Command "Configuration\Export-Configuration"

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

            $profileUri = [UriBuilder]::new($server.Uri)
            $profileUri.UserName = ''
            $profileUri.Password = ''
            $profileUri.Query = ''
            $profileUri.Fragment = ''

            $profile = [AtlassianPS.ServerData]@{
                Id      = $server.Id
                Name    = $server.Name
                Uri     = $profileUri.Uri
                Type    = $server.Type
                Headers = $server.Headers
            }
            $savedServers.Add($profile)
        }
        $export["ServerList"] = $savedServers

        ExportConfiguration -InputObject $export -ErrorAction Stop 3>$null

        Write-Verbose "Function ended"
    }
}
