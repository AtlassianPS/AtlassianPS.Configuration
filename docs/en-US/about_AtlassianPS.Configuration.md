---
Module Name: AtlassianPS.Configuration
online version: https://atlassianps.org/docs/AtlassianPS.Configuration/
locale: en-US
layout: documentation
permalink: /docs/AtlassianPS.Configuration/
hide: true
---
# AtlassianPS.Configuration

## about_AtlassianPS.Configuration

# SHORT DESCRIPTION

AtlassianPS.Configuration is a module that offers a common set of tools to the
<https://AtlassianPS.org> products to handle user-specific configuration.

# LONG DESCRIPTION

This module contains a set of cmdlets for AtlassianPS products,
such as JiraPS and ConfluencePS, to use for storing
and retrieving user settings.

The module shall be imported into the global scope
and thus making the configuration available across all AtlassianPS products
loaded into the same powershell workspace.

The module stores a Hashtable in a private variable - not available in the
global scope.
This Hashtable can be extended with virtually any key-value pair by using the
module's cmdlets.
Such a key-value pair will not produce any change in behavior of any other
cmdlet by itself; the module using this module, AtlassianPS.Configuration,
must implement a usage for the key-value.
A documentation of the currently implemented key-value pairs can be found in
[About AtlassianPS.Configuration Keys](/docs/AtlassianPS.Configuration/about/implemented-keys.html).

## Guides

<div class="reference-index">
    <a href="/docs/AtlassianPS.Configuration/about/implemented-keys.html">Implemented Keys</a>
</div>

This module stores the latest configuration in memory to disk.
By doing so, the module is able to retrieve the last known configuration when
being imported.

## Settings files

The module needs no other module.
It saves to the Enterprise file below and reads all three files when it is imported.
A setting in a later file overrides the same setting in an earlier one; tables and custom objects are merged.

| Scope | Windows | Linux and macOS |
|---|---|---|
| Machine | `%ProgramData%` | second existing folder in `$XDG_CONFIG_DIRS`, or `/etc/xdg` |
| Enterprise | `%AppData%` | first folder in `$XDG_CONFIG_DIRS`, or `~/.local/share` |
| User | `%LocalAppData%` | `$XDG_CONFIG_HOME`, or `~/.config` |

In each folder, the file is `powershell/AtlassianPS/AtlassianPS.Configuration/Configuration.psd1`.

The files hold values only; the module never runs commands from them.
Credentials and secure strings stored as settings are encrypted on Windows only; on Linux and macOS, anyone who can read the file can decode them.
If a file cannot be read, importing the module fails with its path, and the file stays as it is.

# EXAMPLES

Save an endpoint once and retrieve it by name in a later PowerShell session.
The profile contains no credentials.

```powershell
Import-Module AtlassianPS.Configuration
Add-AtlassianServerConfiguration -Name work -Type Jira -Uri 'https://work.atlassian.net'
Get-AtlassianServerConfiguration -Name work
```

With JiraPS 3, pipe the profile to `Connect-Jira` to open a live connection.

```powershell
$token = Read-Host 'Jira API token' -AsSecureString
Get-AtlassianServerConfiguration -Name work | Connect-Jira -EmailAddress 'me@example.com' -ApiToken $token
```

# NOTE

This project is run by the volunteer organization AtlassianPS.
We are always interested in hearing from new users!
Find us on GitHub or Slack, and let us know what you think.

# SEE ALSO

[Commands index](/docs/AtlassianPS.Configuration/commands/)

[Classes index](/docs/AtlassianPS.Configuration/classes/)

[Enumerations index](/docs/AtlassianPS.Configuration/enumerations/)

[AtlassianPS org](https://atlassianps.org)

[AtlassianPS Slack team](https://atlassianps.org/slack)

# KEYWORDS

- Atlassian
- AtlassianPS
- Atlassian Configuration
- Bitbucket Server
- BitbucketPS Server
- Confluence Server
- ConfluencePS Server
- Hipchat Server
- HipchatPS Server
- Jira Server
- JiraPS Server
