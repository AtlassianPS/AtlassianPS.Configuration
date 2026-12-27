---
external help file: AtlassianPS.Configuration-help.xml
Module Name: AtlassianPS.Configuration
online version: https://atlassianps.org/docs/AtlassianPS.Configuration/commands/Get-SavedCredential/
locale: en-US
schema: 2.0.0
layout: documentation
permalink: /docs/AtlassianPS.Configuration/commands/Get-SavedCredential/
---
# Get-SavedCredential

## SYNOPSIS

Lists the saved credentials.

## SYNTAX

```powershell
Get-AtlassianSavedCredential [[-Name] <String>] [-Product <String>] [-Uri <Uri>] [<CommonParameters>]
```

## DESCRIPTION

Returns the credentials that were saved with `Save-AtlassianCredential` or the connect command of a product.
Without parameters, it returns all of them.

`Secret` is a SecureString, and the default display does not show it.
It is empty if it cannot be decrypted, for example because the file was copied from another Windows computer.
Connect again and save the credential to replace it.

## EXAMPLES

### EXAMPLE 1

```powershell
Get-AtlassianSavedCredential
```

Lists the product, name, user, address and authentication method of every saved credential.

### EXAMPLE 2

```powershell
Get-AtlassianSavedCredential -Name work -Product Jira -Uri 'https://work.atlassian.net'
```

Returns the credential only if it was saved for this address.

## PARAMETERS

### -Name

Name of the connection whose credential was saved.

Is not case sensitive.

```yaml
Type: String
Parameter Sets: (All)
Aliases:

Required: False
Position: 1
Default value: None
Accept pipeline input: False
Accept wildcard characters: False
```

### -Product

Name of the product, such as `Jira`.

Is not case sensitive.

```yaml
Type: String
Parameter Sets: (All)
Aliases:

Required: False
Position: Named
Default value: None
Accept pipeline input: False
Accept wildcard characters: False
```

### -Uri

Address the credential was saved for, including the port and path.
A credential of another address on the same host does not match.

```yaml
Type: Uri
Parameter Sets: (All)
Aliases:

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

## OUTPUTS

### AtlassianPS.SavedCredential

## NOTES

## RELATED LINKS

[Save-Credential](../Save-Credential/)

[Remove-SavedCredential](../Remove-SavedCredential/)

[about_AtlassianPS_Authentication](https://atlassianps.org/docs/AtlassianPS.Configuration/about/authentication.html)
