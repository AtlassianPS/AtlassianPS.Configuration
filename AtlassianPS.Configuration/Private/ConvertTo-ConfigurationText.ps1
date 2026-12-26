function ConvertTo-ConfigurationText {
    <#
    .SYNOPSIS
        Convert a value to the text of a settings file.

    .DESCRIPTION
        Writes the format that ConvertFrom-ConfigurationAst reads and that AtlassianPS.Configuration 0.2 can still load.
        Server URIs are written without user information, query and fragment.
        Values of any other type are saved as text.

    .EXAMPLE
        ConvertTo-ConfigurationText -InputObject @{ Message = $messageStyle }

        Returns a hashtable literal with one line per key.
    #>
    [CmdletBinding()]
    [OutputType([String])]
    param(
        [Parameter( Mandatory )]
        [AllowNull()]
        [AllowEmptyString()]
        [AllowEmptyCollection()]
        [Object]
        $InputObject,

        # Indentation of the line the text starts on.
        [String]
        $Indent = ''
    )

    function Format-Text ([String]$Text) {
        "'" + [System.Management.Automation.Language.CodeGeneration]::EscapeSingleQuotedStringContent($Text) + "'"
    }

    if ($null -eq $InputObject) { return "''" }
    if ($InputObject -is [Boolean] -or $InputObject -is [Switch]) { return "`$$([Boolean]$InputObject)" }
    if ($InputObject.GetType() -in [Byte], [Int16], [Int32], [Int64], [UInt32], [Double], [Decimal]) { return "$InputObject" }

    if ($InputObject -is [System.Collections.IDictionary]) {
        # Reading .Keys would return the value of an entry with that name.
        $lines = foreach ($entry in $InputObject.GetEnumerator()) {
            $key = ConvertTo-ConfigurationText -InputObject $entry.Key
            "$Indent  $key = $(ConvertTo-ConfigurationText -InputObject $entry.Value -Indent "$Indent  ")"
        }
        if (-not $lines) { return '@{}' }
        return "@{`n$($lines -join "`n")`n$Indent}"
    }

    if ($InputObject -is [AtlassianPS.MessageStyle]) {
        return "(AtlassianPSMessageStyle -Indent $($InputObject.Indent) -TimeStamp `$$($InputObject.TimeStamp) -BreadCrumbs `$$($InputObject.BreadCrumbs) -FunctionName `$$($InputObject.FunctionName))"
    }
    if ($InputObject -is [AtlassianPS.ServerData]) {
        $uri = Remove-UriSecret -Uri $InputObject.Uri
        $address = if ($uri.IsAbsoluteUri) { $uri.AbsoluteUri } else { $uri.OriginalString }
        $text = "AtlassianPSServerData -Id $($InputObject.Id) -Name $(Format-Text $InputObject.Name) -Uri $(Format-Text $address) -Type '$($InputObject.Type)'"
        if ($InputObject.Headers.PSBase.Count) {
            $text += " -Headers $(ConvertTo-ConfigurationText -InputObject $InputObject.Headers -Indent $Indent)"
        }
        return "($text)"
    }

    if ($InputObject.GetType() -in [Guid], [ConsoleColor]) { return "($($InputObject.GetType().Name) '$InputObject')" }
    if ($InputObject.GetType() -in [DateTime], [DateTimeOffset]) { return "($($InputObject.GetType().Name) '$($InputObject.ToString('o'))')" }
    if ($InputObject -is [ScriptBlock]) { return "(ScriptBlock $(Format-Text $InputObject))" }
    if ($InputObject -is [System.Security.SecureString]) { return "(ConvertTo-SecureString '$(ConvertFrom-SecureString $InputObject)')" }
    if ($InputObject -is [PSCredential]) {
        return "(PSCredential $(Format-Text $InputObject.UserName) '$(ConvertFrom-SecureString $InputObject.Password)')"
    }

    if ($InputObject -is [System.Collections.IEnumerable] -and $InputObject -isnot [String]) {
        $items = @(foreach ($item in $InputObject) { ConvertTo-ConfigurationText -InputObject $item -Indent $Indent })
        # The comma keeps a list with one list in it from being unrolled.
        if ($items.Count -eq 1 -and $items[0].StartsWith('@(')) { return "@(, $($items[0]))" }
        return "@($($items -join ', '))"
    }
    if ($InputObject -is [System.Management.Automation.PSCustomObject]) {
        $table = [Ordered]@{}
        foreach ($property in $InputObject.PSObject.Properties) { $table[$property.Name] = $property.Value }
        $typeName = if ($InputObject.PSTypeNames[0] -ne 'System.Management.Automation.PSCustomObject') {
            " -TypeName $(@($InputObject.PSTypeNames | ForEach-Object { Format-Text $_ }) -join ', ')"
        }
        return "(PSObject $(ConvertTo-ConfigurationText -InputObject $table -Indent $Indent)$typeName)"
    }

    Format-Text $InputObject
}
