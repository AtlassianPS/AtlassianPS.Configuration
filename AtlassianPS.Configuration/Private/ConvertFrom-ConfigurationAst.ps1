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
        return , @(foreach ($element in $Ast.Elements) { , (ConvertFrom-ConfigurationAst -Ast $element) })
    }
    if ($Ast -is [System.Management.Automation.Language.ArrayExpressionAst]) {
        $items = @(
            foreach ($statement in $Ast.SubExpression.Statements) {
                # @(1, 2) holds one statement with two items, so its value is unrolled as PowerShell does.
                $value = ConvertFrom-ConfigurationAst -Ast $statement
                $value
            }
        )
        return , $items
    }
    if ($Ast -isnot [System.Management.Automation.Language.CommandAst]) {
        try { $value = $Ast.SafeGetValue() }
        catch { throw "line $($Ast.Extent.StartLineNumber) holds an expression instead of a value." }
        return $value
    }

    # Parameter binding rejects unknown, incomplete and surplus arguments.
    $converters = @{
        'AtlassianPSMessageStyle' = {
            [CmdletBinding()] param($Indent, $TimeStamp, $BreadCrumbs, $FunctionName)
            [AtlassianPS.MessageStyle]$PSBoundParameters
        }
        'AtlassianPSServerData'   = {
            [CmdletBinding()] param($Id, $Name, $Uri, $Type, $Headers)
            # Older versions saved URIs with user information, queries and fragments; drop them before anything shows the profile.
            $endpoint = $null
            if ([Uri]::TryCreate($Uri, [UriKind]::Absolute, [ref]$endpoint)) { $PSBoundParameters['Uri'] = Remove-UriSecret -Uri $endpoint }
            [AtlassianPS.ServerData](@{} + $PSBoundParameters)
        }
        'ConvertTo-SecureString'  = { [CmdletBinding()] param([String]$Text) ConvertTo-SecureString -String $Text -ErrorAction Stop }
        'PSCredential'            = {
            [CmdletBinding()] param([String]$Name, [String]$EncryptedText)
            [PSCredential]::new($Name, (ConvertTo-SecureString -String $EncryptedText -ErrorAction Stop))
        }
        'PSObject'                = {
            [CmdletBinding()] param([Hashtable]$Property, [String[]]$TypeName)
            $object = [PSCustomObject]$Property
            if ($TypeName) { $object.PSTypeNames.Clear() }
            foreach ($name in $TypeName) { $object.PSTypeNames.Add($name) }
            $object
        }
        'Guid'                    = { [CmdletBinding()] param([Guid]$Value) $Value }
        'DateTime'                = { [CmdletBinding()] param([DateTime]$Value) $Value }
        'DateTimeOffset'          = { [CmdletBinding()] param([DateTimeOffset]$Value) $Value }
        'ConsoleColor'            = { [CmdletBinding()] param([ConsoleColor]$Value) $Value }
        'ScriptBlock'             = { [CmdletBinding()] param([String]$Text) [ScriptBlock]::Create($Text) }
    }
    $line = $Ast.Extent.StartLineNumber
    $typeName = $Ast.GetCommandName()
    if (-not $typeName -or -not $converters.ContainsKey($typeName)) { throw "line $line uses '$typeName', which is not a supported type." }

    $named = @{}
    $values = @()
    $parameterName = $null
    foreach ($element in ($Ast.CommandElements | Select-Object -Skip 1)) {
        if ($element -is [System.Management.Automation.Language.CommandParameterAst]) {
            if ($parameterName) { break }
            $parameterName = $element.ParameterName
            if (-not $element.Argument) { continue }
            $element = $element.Argument
        }
        # Unquoted encrypted text can look like a number, so only its literal text is right.
        if ($typeName -eq 'ConvertTo-SecureString') { $value = $element.Extent.Text.Trim("'`"") }
        else { $value = ConvertFrom-ConfigurationAst -Ast $element }

        if (-not $parameterName) { $values += , $value }
        elseif ($named.ContainsKey($parameterName)) { throw "line $line sets '$parameterName' twice." }
        else { $named[$parameterName] = $value }
        $parameterName = $null
    }
    if ($parameterName) { throw "line $line has no value for '$parameterName'." }

    try { & $converters[$typeName] @values @named }
    catch { throw "line ${line}: $($_.Exception.Message)" }
}
