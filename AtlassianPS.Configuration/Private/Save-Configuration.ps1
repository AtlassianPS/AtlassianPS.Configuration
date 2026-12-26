function Save-Configuration {
    <#
    .SYNOPSIS
        Saves the configuration with server profiles that hold no secrets.

    .DESCRIPTION
        Writes the current configuration to the settings file of the Enterprise scope.
        Server URIs are saved without user information, queries and fragments.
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

        $export = Get-Configuration -AsHashtable
        if ($PSBoundParameters.ContainsKey('ServerList')) {
            $export["ServerList"] = $ServerList
        }

        $export["ServerList"] = [AtlassianPS.ServerData[]]@($export["ServerList"] | Where-Object { $_ })

        # Reading the text back before writing keeps a value that cannot be loaded from replacing a good file.
        try {
            $text = ConvertTo-ConfigurationText -InputObject $export -ErrorAction Stop
            $null = ConvertFrom-ConfigurationText -Text $text
        }
        catch { throw "Cannot save the settings, and the settings file stays as it is: $_" }

        # The calling command has already asked for confirmation.
        $null = New-Item -Path (Split-Path $script:SettingsFile) -ItemType Directory -Force -Confirm:$false -ErrorAction Stop
        Set-Content -LiteralPath $script:SettingsFile -Value $text -Encoding UTF8 -Confirm:$false -ErrorAction Stop

        Write-Verbose "Function ended"
    }
}
