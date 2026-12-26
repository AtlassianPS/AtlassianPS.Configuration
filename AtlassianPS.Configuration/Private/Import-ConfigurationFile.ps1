function Import-ConfigurationFile {
    <#
    .SYNOPSIS
        Read a settings file.

    .DESCRIPTION
        Reads the values of the file without running it.
        A file that cannot be read completely is an error, because the next save would drop what is missing.

    .EXAMPLE
        Import-ConfigurationFile -Path $path

        Returns the settings as a hashtable.
    #>
    [CmdletBinding()]
    [OutputType([Hashtable])]
    param(
        [Parameter( Mandatory )]
        [String]
        $Path
    )

    # Joined lines give the same line endings in values as the PoshCode reader did.
    $text = (Get-Content -LiteralPath $Path -Encoding UTF8 -ErrorAction Stop) -join "`n"
    try { ConvertFrom-ConfigurationText -Text $text }
    catch { throw "Cannot read settings file '$Path': $_" }
}
