function Import-ConfigurationFile {
    <#
    .SYNOPSIS
        Read a settings file.

    .DESCRIPTION
        Parses the file and converts its values without running it.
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

    $tokens = $parseErrors = $null
    try {
        # This decoder rejects invalid bytes; Get-Content would replace them, and the next save would keep the replacement.
        $content = [Text.UTF8Encoding]::new($false, $true).GetString([IO.File]::ReadAllBytes($Path)).TrimStart([Char]0xFEFF)
    }
    catch {
        throw "Cannot read settings file '$Path': $($_.Exception.InnerException.Message)"
    }
    $ast = [System.Management.Automation.Language.Parser]::ParseInput($content, [ref]$tokens, [ref]$parseErrors)
    if ($parseErrors) {
        throw "Cannot read settings file '$Path', line $($parseErrors[0].Extent.StartLineNumber): $($parseErrors[0].Message)"
    }

    $contentTokens = @($tokens | Where-Object { $_.Kind -notin 'NewLine', 'Comment', 'EndOfInput' })
    if (-not $contentTokens) { return @{} }

    # Anything next to the hashtable, such as a begin block, would be lost with the next save.
    $statement = $ast.EndBlock.Statements | Select-Object -First 1
    if (-not $statement -or $statement.Extent.StartOffset -ne $contentTokens[0].Extent.StartOffset -or $statement.Extent.EndOffset -ne $contentTokens[-1].Extent.EndOffset) {
        throw "Cannot read settings file '$Path': it must contain one hashtable."
    }

    try {
        $settings = ConvertFrom-ConfigurationAst -Ast $statement
    }
    catch {
        throw "Cannot read settings file '$Path': $_"
    }
    if ($settings -isnot [Hashtable]) { throw "Cannot read settings file '$Path': it must contain one hashtable." }
    $settings
}
