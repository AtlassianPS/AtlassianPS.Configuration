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
        # This encoding rejects invalid bytes; Get-Content would replace them, and the next save would keep the replacement.
        $content = [IO.File]::ReadAllText($Path, [Text.UTF8Encoding]::new($false, $true))
    }
    catch {
        throw "Cannot read settings file '$Path': $($_.Exception.InnerException.Message)"
    }
    $ast = [System.Management.Automation.Language.Parser]::ParseInput($content, [ref]$tokens, [ref]$parseErrors)
    if ($parseErrors) {
        throw "Cannot read settings file '$Path', line $($parseErrors[0].Extent.StartLineNumber): $($parseErrors[0].Message)"
    }

    $statements = @($ast.EndBlock.Statements)
    if (-not $statements) { return @{} }

    try {
        $settings = ConvertFrom-ConfigurationAst -Ast $statements[0]
    }
    catch {
        throw "Cannot read settings file '$Path': $_"
    }
    if ($statements.Count -gt 1 -or $settings -isnot [Hashtable]) {
        throw "Cannot read settings file '$Path': it must contain one hashtable."
    }
    $settings
}
