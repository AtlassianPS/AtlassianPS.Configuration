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
            $key = ConvertFrom-ConfigurationAst -Ast $pair.Item1
            if ($table.ContainsKey($key)) { throw "line $($pair.Item1.Extent.StartLineNumber) sets '$key' twice." }
            $table[$key] = ConvertFrom-ConfigurationAst -Ast $pair.Item2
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

    # The fields of each type, in the order of values without a name.
    $fields = @{
        'AtlassianPSMessageStyle' = 'Indent', 'TimeStamp', 'BreadCrumbs', 'FunctionName'
        'AtlassianPSServerData'   = 'Id', 'Name', 'Uri', 'Type', 'Headers'
        'ConvertTo-SecureString'  = , 'EncryptedText'
        'PSCredential'            = 'UserName', 'EncryptedText'
        'PSObject'                = 'Property', 'TypeName'
        'Guid'                    = , 'Value'
        'DateTime'                = , 'Value'
        'DateTimeOffset'          = , 'Value'
        'ConsoleColor'            = , 'Value'
        'ScriptBlock'             = , 'Value'
    }
    $optionalFields = 'Indent', 'TimeStamp', 'BreadCrumbs', 'FunctionName', 'Headers', 'TypeName'

    $line = $Ast.Extent.StartLineNumber
    $typeName = $Ast.GetCommandName()
    if (-not $typeName -or -not $fields.ContainsKey($typeName)) { throw "line $line uses '$typeName', which is not a supported type." }

    $data = @{}
    $position = 0
    $fieldName = $null
    foreach ($element in ($Ast.CommandElements | Select-Object -Skip 1)) {
        if ($element -is [System.Management.Automation.Language.CommandParameterAst]) {
            if ($fieldName) { break }
            $fieldName = $element.ParameterName
            if (-not $element.Argument) { continue }
            $element = $element.Argument
        }
        if (-not $fieldName) { $fieldName = $fields[$typeName][$position++] }
        if ($fieldName -notin $fields[$typeName]) { throw "line $line has a value that '$typeName' does not support." }
        if ($data.ContainsKey($fieldName)) { throw "line $line sets '$fieldName' twice." }

        # Unquoted encrypted text can look like a number, so only its literal text is right.
        $data[$fieldName] = if ($fieldName -eq 'EncryptedText') { $element.Extent.Text.Trim("'`"") }
        else { ConvertFrom-ConfigurationAst -Ast $element }
        $fieldName = $null
    }
    if (-not $fieldName) {
        $fieldName = $fields[$typeName] | Where-Object { $_ -notin $optionalFields -and $null -eq $data[$_] } | Select-Object -First 1
    }
    if ($fieldName) { throw "line $line has no value for '$fieldName' of '$typeName'." }

    try {
        switch ($typeName) {
            'AtlassianPSMessageStyle' { [AtlassianPS.MessageStyle]$data }
            'AtlassianPSServerData' {
                # Older versions saved URIs with user information, queries and fragments; drop them before anything shows the profile.
                if ($data['Headers'] -and $data['Headers'] -isnot [Hashtable]) { throw 'the Headers of a server are not a hashtable.' }
                $endpoint = $null
                if ([Uri]::TryCreate($data['Uri'], [UriKind]::Absolute, [ref]$endpoint)) { $data['Uri'] = Remove-UriSecret -Uri $endpoint }
                [AtlassianPS.ServerData]$data
            }
            'ConvertTo-SecureString' { ConvertTo-SecureString -String $data['EncryptedText'] -ErrorAction Stop }
            'PSCredential' { [PSCredential]::new($data['UserName'], (ConvertTo-SecureString -String $data['EncryptedText'] -ErrorAction Stop)) }
            'PSObject' {
                $object = [PSCustomObject][Hashtable]$data['Property']
                if ($data['TypeName']) { $object.PSTypeNames.Clear() }
                foreach ($name in $data['TypeName']) { $object.PSTypeNames.Add($name) }
                $object
            }
            'Guid' { [Guid]$data['Value'] }
            'DateTime' { [DateTime]$data['Value'] }
            'DateTimeOffset' { [DateTimeOffset]$data['Value'] }
            'ConsoleColor' { [ConsoleColor]$data['Value'] }
            'ScriptBlock' { [ScriptBlock]::Create($data['Value']) }
        }
    }
    catch { throw "line ${line}: $($_.Exception.Message)" }
}
