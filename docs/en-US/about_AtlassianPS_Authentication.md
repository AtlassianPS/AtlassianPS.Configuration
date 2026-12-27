---
Module Name: AtlassianPS.Configuration
locale: en-US
schema: 2.0.0
layout: documentation
permalink: /docs/AtlassianPS.Configuration/about/authentication.html
---
# about_AtlassianPS_Authentication

## SHORT DESCRIPTION

Sign in to Atlassian products, keep secrets out of saved files and choose which connection a command uses.

## LONG DESCRIPTION

A **profile** remembers where to connect across PowerShell sessions.
A **connection** signs you in for the current session.
You can connect directly or reuse a saved profile.

The examples use JiraPS 3 and its `Connect-Jira` command.
ConfluencePS and JiraAgilePS still manage authentication separately.

### Connect and work

```powershell
$token = Read-Host 'Jira API token' -AsSecureString
Connect-Jira 'https://work.atlassian.net' -EmailAddress 'me@example.com' -ApiToken $token
Get-JiraIssue -Key PROJ-1
```

The first connection of a product becomes its default, so later commands need no connection parameter.
A connection is named after its host, here `work.atlassian.net`, unless you pass `-Name`.

### Choose how to sign in

| Deployment | Supply | Sent as |
| --- | --- | --- |
| Atlassian Cloud | `-EmailAddress` and `-ApiToken` | Basic authentication with the email address and API token |
| Data Center | `-PersonalAccessToken` | Bearer token, without a username |
| Data Center | `-Credential` with a username and password | Basic authentication |
| Endpoint that allows anonymous access | `-Anonymous` | No authentication |

Request anonymous access explicitly with `-Anonymous`.
The product module's help lists what each deployment supports.

### Pass secrets

Token parameters accept a nonempty string or a SecureString.
Choose one of these three ways to supply a Data Center personal access token (PAT).

```powershell
# Prompt without echoing the token
$token = Read-Host 'Jira PAT' -AsSecureString
Connect-Jira 'https://jira.example.com' -PersonalAccessToken $token

# Secret variable of a CI pipeline
Connect-Jira 'https://jira.example.com' -PersonalAccessToken $env:JIRA_PAT

# Installed SecretManagement vault
Connect-Jira 'https://jira.example.com' -PersonalAccessToken (Get-Secret JiraPat)
```

No secret-management module is required.
A connection keeps its own copy of the secret and never disposes the SecureString you pass.
SecureString limits accidental exposure, but code running in the same process can still read secrets.
Typing a token directly into a command can leave it in history or transcripts.
Use HTTPS because Basic authentication encodes credentials without encrypting them.
JiraPS hides authentication values in debug output, verbose output and the connection display.

### Reuse a site after restarting PowerShell

After a restart, the profile remains available.
Supply your token again to open a new connection, or [save it](#save-your-credential).

![A saved work profile and a separately supplied token go into Connect-Jira, which creates a live work connection that is gone after PowerShell restarts](diagrams/profile.svg)

Save the site once under the name `work`.

```powershell
Add-AtlassianServerConfiguration -Name work -Type Jira -Uri 'https://work.atlassian.net'
```

In each new session, supply the token and connect with the profile.

```powershell
$token = Read-Host 'Jira API token' -AsSecureString
Get-AtlassianServerConfiguration -Name work | Connect-Jira -EmailAddress 'me@example.com' -ApiToken $token
Get-JiraIssue -Key PROJ-1 -Connection work
```

A profile stores the site address, product, name and optional routing headers.
Loading a profile does not sign in.
A piped profile names the connection unless you pass `-Name`.
A profile of another product fails before any request is sent.

Configuration keeps the credentials, cookies and live connection out of the saved profile.
A connection belongs to the PowerShell runspace that created it.
After a restart, and in another runspace, job or process, connect again.
Removing AtlassianPS.Configuration disconnects every connection.

### Save your credential

Pass `-SaveCredential` once, and later sessions connect without a token.

```powershell
$token = Read-Host 'Jira API token' -AsSecureString
Connect-Jira 'https://work.atlassian.net' -EmailAddress 'me@example.com' -ApiToken $token -SaveCredential

# In every later session
Connect-Jira 'https://work.atlassian.net'
```

The credential is saved only after the product accepts it.
It belongs to the connection name and the full address, so connect with the same `-Name` or saved profile and the same address to use it.
A credential is never sent to another address than the one it was saved for.
Authentication parameters take precedence over the saved credential.

To replace a rotated token, connect with the new one and `-SaveCredential`.
To list and remove saved credentials, use these commands.

```powershell
Get-AtlassianSavedCredential
Remove-AtlassianSavedCredential -Name work.atlassian.net -Product Jira
```

Credentials are in `~/.atlassianps/credentials.psd1`, separate from your settings.

| Platform | Protection |
| --- | --- |
| Windows | Encrypted; only your user account on this computer can decrypt the secret |
| Linux and macOS | Not encrypted; only your user account can open the file |

On every platform, programs that run under your account can read the secret.
On Linux and macOS, so can anyone who gets a copy of the file, so leave it out of backups and dotfiles repositories that others can read.
If you need more protection, supply the token from a vault instead.

### Use more than one connection

With the `work` connection from the previous example still open, add a second site called `lab`.
Use `-Connection lab` to send just one command there.

![Commands use the default work connection, one command passes -Connection lab to use the lab connection, and the next command uses work again](diagrams/selection.svg)

```powershell
Select-JiraConnection work
$labToken = Read-Host 'Lab Jira PAT' -AsSecureString
Connect-Jira 'https://jira.lab.example.com' -Name lab -PersonalAccessToken $labToken

Get-JiraIssue -Key PROJ-1                  # work, the default
Get-JiraIssue -Key LAB-7 -Connection lab   # lab, for this command only
Get-JiraIssue -Key PROJ-2                  # work again
```

Later connections leave the default unchanged unless you pass `-Default` to `Connect-Jira`.
`-Connection` takes a connection object or the name of an active connection, and applies to that one command.
To change the default for the rest of the session, run `Select-JiraConnection lab`.
Selecting a default sends no request and writes no configuration.
`Get-JiraConnection` lists the active connections.
Names are unique within a product and are not case sensitive.
Connecting again with the same name, site and user replaces the connection, for example after you rotate a token.
The new connection stays the default if the old one was, and references to the old one stop working.
A name in use for another site or user is an error.

### Disconnect

```powershell
Disconnect-Jira lab
```

Disconnecting removes the connection from this session and invalidates every reference to it.
A saved credential stays saved.
Disconnecting the default leaves no default until you select one or connect again.
To revoke the token itself, use your Atlassian account or Data Center profile.

### Send routing headers

If your proxy or load balancer requires a routing header, save it once with the site.

![Cloud discovery receives only the saved headers. The gateway receives the Cloud credentials. A direct Data Center request sends both the saved headers and the personal access token to your site.](diagrams/routing.svg)

```powershell
Add-AtlassianServerConfiguration -Name internal -Type Jira -Uri 'https://jira.example.com' -Headers @{ 'X-Route' = 'blue' }
$token = Read-Host 'Jira PAT' -AsSecureString
Get-AtlassianServerConfiguration -Name internal | Connect-Jira -PersonalAccessToken $token
```

Saved headers go only to the scheme, host and port of the profile's endpoint.
A Data Center connection sends them, with its authentication, on every request to that site.
A Cloud connection made with `-ApiToken` sends them only to site discovery, which carries no credentials.
Its API requests go to the Atlassian Cloud API gateway with authentication and without the saved headers.

Headers are saved in plain text.
Common credential headers, such as `Authorization`, `Cookie` or `X-API-Key`, are rejected, but secrets in other headers cannot be detected.
Save only non-secret values.

### Not supported

AtlassianPS does not implement browser OAuth, SSO, refresh tokens or automatic token renewal.

## SEE ALSO

[about_JiraPS_Authentication](https://atlassianps.org/docs/JiraPS/about/authentication.html)

[Add-AtlassianServerConfiguration](https://atlassianps.org/docs/AtlassianPS.Configuration/commands/Add-ServerConfiguration/)

[Get-AtlassianServerConfiguration](https://atlassianps.org/docs/AtlassianPS.Configuration/commands/Get-ServerConfiguration/)

[Get-AtlassianSavedCredential](https://atlassianps.org/docs/AtlassianPS.Configuration/commands/Get-SavedCredential/)

[about_AtlassianPS_ConnectionRegistry](https://atlassianps.org/docs/AtlassianPS.Configuration/about/connection-registry.html), for authors of product modules
