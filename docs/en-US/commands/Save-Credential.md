---
external help file: AtlassianPS.Configuration-help.xml
Module Name: AtlassianPS.Configuration
online version: https://atlassianps.org/docs/AtlassianPS.Configuration/commands/Save-Credential/
locale: en-US
schema: 2.0.0
layout: documentation
permalink: /docs/AtlassianPS.Configuration/commands/Save-Credential/
---
# Save-Credential

## SYNOPSIS

Saves the credential of an active connection for later sessions.

## SYNTAX

```powershell
Save-AtlassianCredential [-Connection] <Connection> [-WhatIf] [-Confirm] [<CommonParameters>]
```

## DESCRIPTION

Saves what you signed in with to `~/.atlassianps/credentials.psd1`, separate from your settings.
The entry holds the product, name, address, authentication method, username and secret of the connection.
The connect command of the product uses it when you connect with the same name and address and supply no authentication.
To save a credential while connecting, use the command of the product, such as `Connect-Jira -SaveCredential`.

Saving again with the same product, name and address replaces the secret, for example after you rotate a token.
A name that is already saved for another address is an error.

On Windows, the secret is encrypted, and only your user account on this computer can decrypt it.
On Linux and macOS, the secret is not encrypted, and the command warns about it.
The command removes the access of other users from the folder and the file, and saves nothing if that fails.

## EXAMPLES

### EXAMPLE 1

```powershell
(Get-AtlassianConnectionRegistry -Product Jira).List() | Save-AtlassianCredential
```

Saves the credentials of all open Jira connections.

## PARAMETERS

### -Connection

The active connection whose credential to save.
An anonymous connection has no credential to save.

```yaml
Type: Connection
Parameter Sets: (All)
Aliases:

Required: True
Position: 1
Default value: None
Accept pipeline input: True (ByValue)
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

### AtlassianPS.Connection

## OUTPUTS

## NOTES

## RELATED LINKS

[Get-SavedCredential](../Get-SavedCredential/)

[Remove-SavedCredential](../Remove-SavedCredential/)

[about_AtlassianPS_Authentication](https://atlassianps.org/docs/AtlassianPS.Configuration/about/authentication.html)
