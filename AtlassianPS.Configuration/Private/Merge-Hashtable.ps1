function Merge-Hashtable {
    <#
    .SYNOPSIS
        Update a hashtable with the entries of another one.

    .DESCRIPTION
        Merges a table or custom object inside both hashtables in the same way instead of replacing it.

    .EXAMPLE
        Merge-Hashtable -Base $settings -Update @{ Extra = @{ Color = 'Blue' } }

        Sets the color and keeps the other entries of Extra.
    #>
    [CmdletBinding()]
    [OutputType([Void])]
    param(
        [Parameter( Mandatory )]
        [Hashtable]
        $Base,

        [Parameter( Mandatory )]
        [Hashtable]
        $Update
    )

    foreach ($entry in $Update.GetEnumerator()) {
        $current = $Base[$entry.Key]
        if ($current -is [Hashtable] -and $entry.Value -is [Hashtable]) {
            Merge-Hashtable -Base $current -Update $entry.Value
        }
        elseif ($current -is [System.Management.Automation.PSCustomObject] -and $entry.Value -is [System.Management.Automation.PSCustomObject]) {
            $properties = ConvertTo-Hashtable -InputObject $current
            Merge-Hashtable -Base $properties -Update (ConvertTo-Hashtable -InputObject $entry.Value)
            # -NotePropertyMembers rejects an empty table and values that are null.
            foreach ($property in $properties.GetEnumerator()) {
                Add-Member -InputObject $current -NotePropertyName $property.Key -NotePropertyValue $property.Value -Force
            }
        }
        else { $Base[$entry.Key] = $entry.Value }
    }
}
