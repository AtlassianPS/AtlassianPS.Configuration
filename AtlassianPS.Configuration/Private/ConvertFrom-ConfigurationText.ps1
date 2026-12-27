function ConvertFrom-ConfigurationText {
    <#
    .SYNOPSIS
        Convert the text of a settings file to a hashtable.

    .DESCRIPTION
        Parses the text and converts its values without running it.
        Anything but one hashtable of values is an error.

    .EXAMPLE
        ConvertFrom-ConfigurationText -Text "@{ Color = 'Blue' }"

        Returns a hashtable with the entry Color.
    #>
    [CmdletBinding()]
    [OutputType([Hashtable])]
    param(
        [Parameter( Mandatory )]
        [AllowEmptyString()]
        [String]
        $Text
    )

    $parseErrors = $null
    $ast = [System.Management.Automation.Language.Parser]::ParseInput($Text, [ref]$null, [ref]$parseErrors)
    # The message of the parser can repeat text of the file, which may hold a password.
    if ($parseErrors) { throw "line $($parseErrors[0].Extent.StartLineNumber) has a syntax error." }

    # Allowing only the syntax of values keeps everything else, such as redirections and traps, from being ignored.
    $supportedSyntax = 'ScriptBlock', 'NamedBlock', 'StatementBlock', 'Pipeline', 'CommandExpression', 'ParenExpression', 'Hashtable', 'ArrayLiteral',
    'ArrayExpression', 'StringConstantExpression', 'ConstantExpression', 'VariableExpression', 'Command', 'CommandParameter'
    $unsupported = $ast.Find({ ($args[0].GetType().Name -replace 'Ast$') -notin $supportedSyntax }, $true)
    if ($unsupported) { throw "line $($unsupported.Extent.StartLineNumber) holds an expression instead of a value." }

    # Unnamed is false for a file with blocks such as begin.
    if (-not $ast.EndBlock.Unnamed -or $ast.EndBlock.Statements.Count -gt 1) { throw 'it must contain one hashtable.' }
    if (-not $ast.EndBlock.Statements) { return @{} }

    $settings = ConvertFrom-ConfigurationAst -Ast $ast.EndBlock.Statements[0]
    if ($settings -isnot [Hashtable]) { throw 'it must contain one hashtable.' }

    # Converting such an entry later would repeat it in the error, and it may hold a password.
    if ($settings['ServerList'] | Where-Object { $_ -and $_ -isnot [AtlassianPS.ServerData] }) { throw 'ServerList holds an entry that is not a server.' }

    $settings
}
