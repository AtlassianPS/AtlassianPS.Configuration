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

    $parseErrors = $null
    # The quotes turn the missing content of an empty file into an empty text.
    $content = "$(Get-Content -LiteralPath $Path -Raw -Encoding UTF8 -ErrorAction Stop)"
    $ast = [System.Management.Automation.Language.Parser]::ParseInput($content, [ref]$null, [ref]$parseErrors)
    if ($parseErrors) {
        throw "Cannot read settings file '$Path', line $($parseErrors[0].Extent.StartLineNumber): $($parseErrors[0].Message)"
    }

    # Allowing only the syntax of values keeps everything else, such as redirections and traps, from being ignored.
    $supportedSyntax = 'ScriptBlock', 'NamedBlock', 'StatementBlock', 'Pipeline', 'CommandExpression', 'ParenExpression', 'Hashtable', 'ArrayLiteral',
    'ArrayExpression', 'StringConstantExpression', 'ConstantExpression', 'VariableExpression', 'Command', 'CommandParameter'
    $unsupported = $ast.Find({ ($args[0].GetType().Name -replace 'Ast$') -notin $supportedSyntax }, $true)
    if ($unsupported) {
        throw "Cannot read settings file '$Path': line $($unsupported.Extent.StartLineNumber) holds an expression instead of a value."
    }

    # Unnamed is false for a file with blocks such as begin.
    if (-not $ast.EndBlock.Unnamed -or $ast.EndBlock.Statements.Count -gt 1) { throw "Cannot read settings file '$Path': it must contain one hashtable." }
    if (-not $ast.EndBlock.Statements) { return @{} }

    try {
        $settings = ConvertFrom-ConfigurationAst -Ast $ast.EndBlock.Statements[0]
    }
    catch {
        throw "Cannot read settings file '$Path': $_"
    }
    if ($settings -isnot [Hashtable]) { throw "Cannot read settings file '$Path': it must contain one hashtable." }
    $settings
}
