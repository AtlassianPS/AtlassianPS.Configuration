function ConvertFrom-ConfigurationAst {
    <#
    .SYNOPSIS
        Convert a parsed value of a settings file to an object.

    .DESCRIPTION
        Supports hashtables, arrays, constants and the type names that ConvertTo-ConfigurationText writes, such as (AtlassianPSServerData -Id 1 ...).
        The type names look like commands but nothing is invoked; any other command is an error.

    .EXAMPLE
        ConvertFrom-ConfigurationAst -Ast $ast.EndBlock.Statements[0]

        Returns the value of the first statement.
    #>
    [CmdletBinding()]
    [OutputType([Object])]
    [System.Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSAvoidUsingConvertToSecureStringWithPlainText', '', Justification = 'The text is encrypted.')]
    param(
        [Parameter( Mandatory )]
        [System.Management.Automation.Language.Ast]
        $Ast
    )

    while ($true) {
        if ($Ast -is [System.Management.Automation.Language.PipelineAst] -and $Ast.PipelineElements.Count -eq 1) { $Ast = $Ast.PipelineElements[0] }
        elseif ($Ast -is [System.Management.Automation.Language.CommandExpressionAst]) { $Ast = $Ast.Expression }
        elseif ($Ast -is [System.Management.Automation.Language.ParenExpressionAst]) { $Ast = $Ast.Pipeline }
        else { break }
    }

    if ($Ast -is [System.Management.Automation.Language.HashtableAst]) {
        $table = @{}
        foreach ($pair in $Ast.KeyValuePairs) {
            $table[(ConvertFrom-ConfigurationAst -Ast $pair.Item1)] = ConvertFrom-ConfigurationAst -Ast $pair.Item2
        }
        return $table
    }
    if ($Ast -is [System.Management.Automation.Language.ArrayLiteralAst]) {
        $items = foreach ($element in $Ast.Elements) { , (ConvertFrom-ConfigurationAst -Ast $element) }
        return , @($items)
    }
    if ($Ast -is [System.Management.Automation.Language.ArrayExpressionAst]) {
        $items = foreach ($statement in $Ast.SubExpression.Statements) {
            # @(1, 2) holds one statement with two items, so its value is unrolled as PowerShell does.
            $value = ConvertFrom-ConfigurationAst -Ast $statement
            $value
        }
        return , @($items)
    }
    if ($Ast -isnot [System.Management.Automation.Language.CommandAst]) {
        try { $value = $Ast.SafeGetValue() }
        catch { throw "line $($Ast.Extent.StartLineNumber) holds an expression instead of a value." }
        return $value
    }

    $typeName = $Ast.GetCommandName()
    if ($typeName -eq 'ConvertTo-SecureString') {
        # Unquoted encrypted text can look like a number, so only its literal text is right.
        return ConvertTo-SecureString -String $Ast.CommandElements[1].Extent.Text.Trim("'`"")
    }

    $named = @{}
    $values = [System.Collections.Generic.List[Object]]::new()
    $parameterName = $null
    foreach ($element in ($Ast.CommandElements | Select-Object -Skip 1)) {
        if ($element -is [System.Management.Automation.Language.CommandParameterAst]) {
            $parameterName = $element.ParameterName
            if (-not $element.Argument) { continue }
            $element = $element.Argument
        }
        $value = ConvertFrom-ConfigurationAst -Ast $element
        if ($parameterName) { $named[$parameterName] = $value }
        else { $values.Add($value) }
        $parameterName = $null
    }

    switch ($typeName) {
        'AtlassianPSMessageStyle' { return [AtlassianPS.MessageStyle]$named }
        'AtlassianPSServerData' {
            # Older versions saved URIs with user information, queries and fragments; drop them before anything shows the profile.
            $endpoint = $null
            if ([Uri]::TryCreate($named['Uri'], [UriKind]::Absolute, [ref]$endpoint)) {
                $named['Uri'] = Remove-UriSecret -Uri $endpoint
            }
            return [AtlassianPS.ServerData]$named
        }
        'Guid' { return [Guid]$values[0] }
        'DateTime' { return [DateTime]$values[0] }
        'DateTimeOffset' { return [DateTimeOffset]$values[0] }
        'ConsoleColor' { return [ConsoleColor]$values[0] }
        'ScriptBlock' { return [ScriptBlock]::Create($values[0]) }
        'PSCredential' { return [PSCredential]::new($values[0], (ConvertTo-SecureString -String $values[1])) }
        'PSObject' { return [PSCustomObject]$values[0] }
        default { throw "line $($Ast.Extent.StartLineNumber) uses '$typeName', which is not a supported type." }
    }
}
