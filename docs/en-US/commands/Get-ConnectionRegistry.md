---
external help file: AtlassianPS.Configuration-help.xml
Module Name: AtlassianPS.Configuration
online version: https://atlassianps.org/docs/AtlassianPS.Configuration/commands/Get-ConnectionRegistry/
locale: en-US
schema: 2.0.0
layout: documentation
permalink: /docs/AtlassianPS.Configuration/commands/Get-ConnectionRegistry/
---
# Get-ConnectionRegistry

## SYNOPSIS

Returns the live connection registry of one product, for product modules.

## SYNTAX

```powershell
Get-AtlassianConnectionRegistry [-Product] <String> [<CommonParameters>]
```

## DESCRIPTION

Product modules such as JiraPS keep their named live connections in an `AtlassianPS.ConnectionRegistry`.
This command returns the registry of the requested product, creating it on first use.
Each product has its own names and its own default connection.

Users do not call this command.
They connect, list, select and disconnect with the product's own commands, such as `Connect-Jira`.

The registry lives in the scope of this module, so each runspace and each import of AtlassianPS.Configuration has its own connections.
Removing the module disconnects all of them.
Disposing a registry disconnects its product's connections and the next call returns a fresh registry.

## EXAMPLES

### EXAMPLE 1

```powershell
$registry = AtlassianPS.Configuration\Get-AtlassianConnectionRegistry -Product Example
$candidate = $registry.NewCandidate('docs', 'https://example.com', 'Anonymous', $null, $null, $null)
try {
    # Validate the endpoint and identity with the product's API, then:
    $candidate.SetValidationResult('Server', $null)
    $null = $registry.Register($candidate, $false)
}
finally {
    if ($candidate.State -ne 'Active') { $candidate.Dispose() }
}
$registry.Resolve($null)
```

Creates a candidate connection, validates it and registers it.
The caller owns a candidate and its copied secret until `Register` succeeds, so it disposes a candidate that was not registered.
The first registered connection of a product becomes its default, which `Resolve($null)` returns.
`Resolve` throws when no connection is selected, and when it is passed a disconnected connection or one of another product.

### EXAMPLE 2

```powershell
$registry = AtlassianPS.Configuration\Get-AtlassianConnectionRegistry -Product Example
$connection = $registry.Find('docs')
if ($connection) { $registry.Disconnect($connection) }
```

Finds a connection by name and disconnects it.
`Find` returns nothing when no connection has that name.

## PARAMETERS

### -Product

Name of the product whose registry to return, such as `Jira` or `Confluence`.

Is not case sensitive.

```yaml
Type: String
Parameter Sets: (All)
Aliases:

Required: True
Position: 1
Default value: None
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

## OUTPUTS

### AtlassianPS.ConnectionRegistry

## NOTES

The registry and connection methods are described in [about_AtlassianPS_ConnectionRegistry](../../about/connection-registry.html).

## RELATED LINKS

[about_AtlassianPS_ConnectionRegistry](../../about/connection-registry.html)

[about_AtlassianPS_Authentication](../../about/authentication.html)
