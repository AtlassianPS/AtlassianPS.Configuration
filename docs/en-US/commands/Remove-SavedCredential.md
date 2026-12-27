---
external help file: AtlassianPS.Configuration-help.xml
Module Name: AtlassianPS.Configuration
online version: https://atlassianps.org/docs/AtlassianPS.Configuration/commands/Remove-SavedCredential/
locale: en-US
schema: 2.0.0
layout: documentation
permalink: /docs/AtlassianPS.Configuration/commands/Remove-SavedCredential/
---
# Remove-SavedCredential

## SYNOPSIS

Removes a saved credential.

## SYNTAX

```powershell
Remove-AtlassianSavedCredential [-Name] <String> -Product <String> [-WhatIf] [-Confirm] [<CommonParameters>]
```

## DESCRIPTION

Removes the credential from `~/.atlassianps/credentials.psd1`.
Open connections stay connected.
The token itself stays valid until you revoke it in your Atlassian account or Data Center profile.

## EXAMPLES

### EXAMPLE 1

```powershell
Remove-AtlassianSavedCredential -Name work -Product Jira
```

Removes the Jira credential named `work`.

### EXAMPLE 2

```powershell
Get-AtlassianSavedCredential | Remove-AtlassianSavedCredential
```

Removes every saved credential.

## PARAMETERS

### -Name

Name of the saved credential.

Is not case sensitive.

```yaml
Type: String
Parameter Sets: (All)
Aliases:

Required: True
Position: 1
Default value: None
Accept pipeline input: True (ByPropertyName)
Accept wildcard characters: False
```

### -Product

Name of the product, such as `Jira`.

Is not case sensitive.

```yaml
Type: String
Parameter Sets: (All)
Aliases:

Required: True
Position: Named
Default value: None
Accept pipeline input: True (ByPropertyName)
Accept wildcard characters: False
```

### -WhatIf

Shows what would happen if the command runs.
The command is not run.

```yaml
Type: SwitchParameter
Parameter Sets: (All)
Aliases: wi

Required: False
Position: Named
Default value: None
Accept pipeline input: False
Accept wildcard characters: False
```

### -Confirm

Prompts you for confirmation before running the command.

```yaml
Type: SwitchParameter
Parameter Sets: (All)
Aliases: cf

Required: False
Position: Named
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

### AtlassianPS.SavedCredential

## OUTPUTS

## NOTES

## RELATED LINKS

[Get-SavedCredential](../Get-SavedCredential/)

[Save-Credential](../Save-Credential/)

[about_AtlassianPS_Authentication](https://atlassianps.org/docs/AtlassianPS.Configuration/about/authentication.html)
