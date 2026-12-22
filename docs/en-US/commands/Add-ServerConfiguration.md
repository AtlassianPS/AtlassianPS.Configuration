---
external help file: AtlassianPS.Configuration-help.xml
Module Name: AtlassianPS.Configuration
online version: https://atlassianps.org/docs/AtlassianPS.Configuration/commands/Add-ServerConfiguration/
locale: en-US
schema: 2.0.0
layout: documentation
permalink: /docs/AtlassianPS.Configuration/commands/Add-ServerConfiguration/
---
# Add-ServerConfiguration

## SYNOPSIS

Stores a new Server entry for the module to known with what server it should talk to.

## SYNTAX

```powershell
Add-AtlassianServerConfiguration [-Uri] <Uri> [[-Name] <String>]
 [-Type] <ServerType> [[-Headers] <Hashtable>] [<CommonParameters>]
```

## DESCRIPTION

This function allows for several Server object to be stored in memory.
Stored servers are used by the commands in order to know with what server to communicate.

The stored servers can be exported to file with [Export-Configuration](https://github.com/PoshCode/Configuration).  
_Exported servers will be imported automatically when the module is loaded._

## EXAMPLES

### EXAMPLE 1

```powershell
Add-AtlassianServerConfiguration -Uri "https://server.com/" -Name "Server Prod" -Type "Jira"
```

This command will store the Jira server address and name in memory and allow other
commands to identify the server by the name "Server Prod"

### EXAMPLE 2

```powershell
Add-AtlassianServerConfiguration -Uri "https://server.com/" -Type "Jira"
```

This command will store the Jira server address with the name "server.com" in memory and allow other
commands to identify the server by the name "Server Prod"

### EXAMPLE 3

```powershell
Add-AtlassianServerConfiguration -Uri "https://jira.example.com" -Name "work" -Type "Jira" -Headers @{ "X-Route" = "blue" }
```

This command stores the server with a header that the company's proxy routes by.
Product modules send the header with every request to `https://jira.example.com` made through a connection to this server.

## PARAMETERS

### -Uri

Absolute HTTP or HTTPS server endpoint without user information, a query string or a fragment.

```yaml
Type: Uri
Parameter Sets: (All)
Aliases: Url, Address

Required: True
Position: 1
Default value: None
Accept pipeline input: True (ByPropertyName, ByValue)
Accept wildcard characters: False
```

### -Name

Name with which this server will be stored.

If no name is provided, the "Authority" of the address will be used.
This value must be unique.

In case the ServerName was already saved, an error is written and the existing entry is not changed.

Example for "Authority":
  `https://**www.google.com**/maps` --> `www.google.com`

Is not case sensitive

```yaml
Type: String
Parameter Sets: (All)
Aliases: ServerName, Alias

Required: False
Position: 2
Default value: $Uri.Authority
Accept pipeline input: True (ByPropertyName)
Accept wildcard characters: False
```

### -Type

Type of the server to store.

This can be:

* Bitbucket
* Confluence
* Jira

```yaml
Type: ServerType
Parameter Sets: (All)
Aliases:
Accepted values: BITBUCKET, CONFLUENCE, JIRA

Required: True
Position: 3
Default value: None
Accept pipeline input: True (ByPropertyName)
Accept wildcard characters: False
```

### -Headers

Custom HTTP headers that product modules send with every request to this server, such as headers a proxy or load balancer routes by.

When copying a profile to a different scheme, host or port, supply `-Headers` explicitly to set headers for the new server.
Header names are not case sensitive.
Values must be one line of printable ASCII text.
Headers are saved in plain text, so they must not carry secrets.
The module rejects common credential headers such as `Authorization`, `Cookie` and `X-API-Key`, and managed headers such as `Host`, `Content-Type` and `Content-Length`.
It cannot detect secrets in arbitrary header values.
Supply authentication when connecting instead.

Product modules send these headers only to the scheme, host and port of `-Uri`, not to an endpoint discovered from it, such as the Atlassian Cloud API gateway.

```yaml
Type: Hashtable
Parameter Sets: (All)
Aliases:

Required: False
Position: 4
Default value: None
Accept pipeline input: True (ByPropertyName)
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

## NOTES

## RELATED LINKS

[AtlassianPS.ServerData](../../classes/AtlassianPS.ServerData/)

[Get-ServerConfiguration](../Get-ServerConfiguration/)

[Remove-ServerConfiguration](../Remove-ServerConfiguration/)

[Export-Configuration](https://github.com/PoshCode/Configuration)
