---
external help file: AtlassianPS.Configuration-help.xml
Module Name: AtlassianPS.Configuration
online version: https://atlassianps.org/docs/AtlassianPS.Configuration/commands/Write-DebugMessage/
locale: en-US
schema: 2.0.0
layout: documentation
permalink: /docs/AtlassianPS.Configuration/commands/Write-DebugMessage/
---
# Write-DebugMessage

## SYNOPSIS

Writes a debug message while preserving the current debug preference.

## SYNTAX

### Message (Default)

```powershell
Write-AtlassianDebugMessage [[-Message] <string>] [[-Cmdlet] <PSCmdlet>] [-BreakPoint] [<CommonParameters>]
```

### BoundParameters

```powershell
Write-AtlassianDebugMessage -BoundParameters <IDictionary> [-BreakPoint] [-Cmdlet <PSCmdlet>] [<CommonParameters>]
```

## DESCRIPTION

Writes debug output and restores the original `$DebugPreference` value after processing.
Output follows the caller's debug preference, including a caller's `-Debug` or `-Debug:$false`, also when the caller is in another module.

Message formatting follows the configured message style settings (`Breadcrumbs`, `Indent`, `FunctionName`, and `TimeStamp`).

Use `-BoundParameters` to trace command inputs before converting them to text.
Authentication values, headers and request bodies are redacted.
A `-Headers` dictionary shows its valid header names; only `Accept` and `Content-Type` show their values, and only when those are single-line printable ASCII strings.
Each parameter is written on its own line, so the console width does not cut it.
The first line names the parameter set when the caller defines parameter sets.
URI values omit user information, queries and fragments.
Complex objects are represented by their type name.
The input dictionary is unchanged.
An explicit `-Debug:$false` suppresses output even when the caller enables debug.
Arbitrary `-Message` text is written as supplied; callers must omit secrets.

## EXAMPLES

### EXAMPLE 1

```powershell
$DebugPreference = 'Continue'
Write-AtlassianDebugMessage -Message 'Shared runtime diagnostic message.'
```

Writes the debug message and keeps the same debug preference in scope.

### EXAMPLE 2

```powershell
Set-AtlassianConfiguration -Name Message -Value ([AtlassianPS.MessageStyle]::new(2, $false, $true, $false))
Write-AtlassianDebugMessage -Message 'Shared runtime diagnostic message.'
```

Writes a breadcrumb line and an indented debug message based on the configured message style.

### EXAMPLE 3

```powershell
function Invoke-Example {
    [CmdletBinding()]
    param([String] $Key, [SecureString] $ApiToken)

    Write-AtlassianDebugMessage -BoundParameters $PSBoundParameters -Cmdlet $PSCmdlet
}

Invoke-Example -Key 'TEST-1' -ApiToken ([SecureString]::new()) -Debug
```

Writes the command inputs with the token redacted.

## PARAMETERS

### -BoundParameters

Bound command parameters to format as a `PSBoundParameters` debug message.
In a command, use `Write-AtlassianDebugMessage -BoundParameters $PSBoundParameters -Cmdlet $PSCmdlet`.

```yaml
Type: IDictionary
Parameter Sets: BoundParameters
Aliases:

Required: True
Position: Named
Default value: None
Accept pipeline input: False
Accept wildcard characters: False
```

### -Message

Message to write to the debug stream.

```yaml
Type: String
Parameter Sets: Message
Aliases:

Required: False
Position: 0
Default value: None
Accept pipeline input: True (ByValue)
Accept wildcard characters: False
```

### -BreakPoint

When set, keeps the caller's debug preference, so `Inquire` prompts, instead of lowering it to `Continue`.

```yaml
Type: SwitchParameter
Parameter Sets: (All)
Aliases:

Required: False
Position: Named
Default value: False
Accept pipeline input: False
Accept wildcard characters: False
```

### -Cmdlet

Optional cmdlet context used for function-name formatting.
Defaults to the `$PSCmdlet` of the calling advanced function, also when it belongs to another module.
In the Message parameter set, this is the second positional argument.

```yaml
Type: PSCmdlet
Parameter Sets: (All)
Aliases:

Required: False
Position: 1
Default value: Caller $PSCmdlet
Accept pipeline input: False
Accept wildcard characters: False
```

### CommonParameters

This cmdlet supports the common parameters: -Debug, -ErrorAction,
-ErrorVariable, -InformationAction, -InformationVariable, -OutVariable,
-OutBuffer, -PipelineVariable, -Verbose, -WarningAction, and -WarningVariable.
For more information, see about_CommonParameters
(<http://go.microsoft.com/fwlink/?LinkID=113216>).

## INPUTS

System.String

## OUTPUTS

None

## NOTES

## RELATED LINKS

[Write-NonTerminatingError](../Write-NonTerminatingError/)

[Write-VerboseMessage](../Write-VerboseMessage/)
