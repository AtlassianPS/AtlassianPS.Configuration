---
external help file: AtlassianPS.Configuration-help.xml
Module Name: AtlassianPS.Configuration
online version: https://atlassianps.org/docs/AtlassianPS.Configuration/commands/Resolve-RequestContext/
locale: en-US
schema: 2.0.0
layout: documentation
permalink: /docs/AtlassianPS.Configuration/commands/Resolve-RequestContext/
---
# Resolve-RequestContext

## SYNOPSIS

Resolve the connection or request context for one product operation.

## SYNTAX

### __AllParameterSets

```powershell
Resolve-AtlassianRequestContext [-Product] <string> [[-RequestContext] <AtlassianPS.Connection>] [[-Connection] <AtlassianPS.Connection>] [[-ConnectionName] <string>] [<CommonParameters>]
```

## DESCRIPTION

Resolve the connection or request context for one product operation.

This is a module integration API.
Use the product Connect command for ordinary sign-in.

## EXAMPLES

### EXAMPLE 1

```powershell
$candidate = New-AtlassianConnectionContext -Name example -Product Jira -BaseUri https://jira.example.com -Anonymous
$candidate.SetValidationResult('Server', $null)
$connection = Register-AtlassianConnection -Connection $candidate
$context = Resolve-AtlassianRequestContext -Product Jira -ConnectionName example
$connection | Disconnect-AtlassianConnection
```

Resolve a Jira connection by name without changing the default.

### EXAMPLE 2

```powershell
$context = New-AtlassianConnectionContext -Product Jira -BaseUri https://jira.example.com -Anonymous
# The product module validates the endpoint and identity here, then records the result.
$context.SetValidationResult('Server', $null)
$context.MakeStandalone()
$context = Resolve-AtlassianRequestContext -Product Jira -RequestContext $context
$context.Dispose()
```

Use a validated context for one request without registering it.
MakeStandalone requires the validation result first.

## PARAMETERS

### -Product

Product that owns this connection, such as Jira.

```yaml
Type: String
Parameter Sets: (All)
Aliases: None

Required: True
Position: 0
Default value: None
Accept pipeline input: False
Accept wildcard characters: False
```

### -RequestContext

Context to reuse for the requested product: a registered connection, a standalone context, or a candidate that the product module is still validating.
Cannot be combined with Connection or ConnectionName.
Invalid, disconnected, or foreign contexts are rejected.

```yaml
Type: Connection
Parameter Sets: (All)
Aliases: None

Required: False
Position: 1
Default value: None
Accept pipeline input: False
Accept wildcard characters: False
```

### -Connection

Live connection object from this shared runtime.
Removed and deserialized handles are rejected.

```yaml
Type: Connection
Parameter Sets: (All)
Aliases: None

Required: False
Position: 2
Default value: None
Accept pipeline input: False
Accept wildcard characters: False
```

### -ConnectionName

Friendly name of an active connection for the requested product.
It is not a URL or profile name.

```yaml
Type: String
Parameter Sets: (All)
Aliases: None

Required: False
Position: 3
Default value: None
Accept pipeline input: False
Accept wildcard characters: False
```

### CommonParameters

Supports the standard PowerShell common parameters.

## INPUTS

### AtlassianPS.Connection

## OUTPUTS

### AtlassianPS.Connection

## NOTES

Live connections are local to one runspace and are never saved as profiles.

## RELATED LINKS

[Online Version](https://atlassianps.org/docs/AtlassianPS.Configuration/commands/Resolve-RequestContext/)

[Shared authentication](https://atlassianps.org/docs/AtlassianPS.Configuration/about/authentication.html)
