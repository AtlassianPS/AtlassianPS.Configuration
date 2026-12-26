function Merge-Hashtable {
    <#
    .SYNOPSIS
        Update a hashtable with the entries of another one.

    .DESCRIPTION
        Merges a table inside both hashtables in the same way instead of replacing it.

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
        if ($entry.Value -is [Hashtable] -and $Base[$entry.Key] -is [Hashtable]) {
            Merge-Hashtable -Base $Base[$entry.Key] -Update $entry.Value
        }
        else { $Base[$entry.Key] = $entry.Value }
    }
}
