---
Module Name: AtlassianPS.Configuration
locale: en-US
schema: 2.0.0
layout: documentation
permalink: /docs/AtlassianPS.Configuration/about/authentication.html
---
# about_AtlassianPS_Authentication

## SHORT DESCRIPTION

Named live connections, authentication inputs and non-secret profiles shared by AtlassianPS product modules.

## LONG DESCRIPTION

AtlassianPS product modules connect with their own commands, such as `Connect-Jira`.
This module holds the connections they create and the endpoint profiles you save.
JiraPS uses these connections; ConfluencePS and JiraAgilePS keep their own authentication until they adopt them.

### Authentication inputs

Username and password use a PSCredential.
Atlassian Cloud uses an email address with an API token for Basic authentication.
Data Center uses a personal access token for Bearer authentication, without a username.
Product modules decide which methods their APIs support.
Anonymous access must be requested explicitly.

Token parameters accept a nonempty string or a SecureString.
A CI secret variable can be passed directly.
For an interactive secret, use `Read-Host -AsSecureString`.
The output of an installed vault's `Get-Secret` works too; no secret-management module is required.

```powershell
$token = Read-Host 'Jira API token' -AsSecureString
# In CI, pass $env:JIRA_API_TOKEN to the same parameter.
```

A connection keeps its own copy of a secret and never disposes the caller's SecureString.
SecureString limits accidental exposure; code running in the same process can still read secrets.
Passing a string does not remove it from history, tracing or earlier copies.
Basic authentication encodes the email and token as base64; HTTPS protects them in transit.
Diagnostics and display properties exclude authentication.

### Connections

The first connection of a product becomes its default.
Later connections leave that default unchanged unless they ask to become the default.
Selecting another default needs no request to the server and writes no configuration.
A connection passed to one command applies to that command only.

Names are unique within a product and are not case sensitive.
Disconnecting removes the connection from this session and invalidates every reference to it.
Disconnecting the default leaves no default until you select one or connect again.
Disconnecting does not revoke tokens.

Connections belong to the PowerShell runspace that created them.
Connect again in another runspace, job or process.
Removing AtlassianPS.Configuration disconnects every connection.
Serialization cannot save or transfer a live connection.

### Saved profiles

A profile saves a name, an endpoint, a product type and optional custom headers, and nothing else.
Loading a profile does not sign in.
Connect with the product module, using the profile's endpoint and the authentication you supply each time.
Live connections, credentials, cookies and certificates are never saved.

Custom headers are for values such as proxy or load-balancer routing headers.
Headers are saved in plain text.
The module rejects common credential header names, but it cannot detect secrets in arbitrary values.
Every connection made from the profile sends them to the scheme, host and port of the profile's endpoint, and to no other address, such as the Atlassian Cloud API gateway.

```powershell
Add-AtlassianServerConfiguration -Name work -Type Jira -Uri 'https://jira.example.com' -Headers @{ 'X-Route' = 'blue' }
Get-AtlassianServerConfiguration work | Connect-Jira -PersonalAccessToken $token
```

### For module authors

A product module reaches the connections of its product through [Get-AtlassianConnectionRegistry](../commands/Get-ConnectionRegistry/).
Call it for each operation rather than caching the result, because reimporting AtlassianPS.Configuration replaces the registry.

The `AtlassianPS.ConnectionRegistry` returned has these members:

| Member | Purpose |
| --- | --- |
| `NewCandidate(name, uri, authenticationMode, emailAddress, credential, token)` | Validates the name, the endpoint and the authentication inputs, and returns an unregistered candidate. `authenticationMode` is `Credential`, `ApiToken`, `PersonalAccessToken` or `Anonymous`; pass `$null` for inputs the mode does not use. |
| `NewCandidate(name, uri, authenticationMode, emailAddress, credential, token, headers)` | The same, with the custom headers of a profile. The candidate validates and keeps its own copy of them. |
| `Register(candidate, makeDefault)` | Registers a validated candidate. The first registration of a product becomes its default. |
| `Find(name)` | Returns the connection with that name, or `$null`. An empty name throws. |
| `List()` | Returns the connections in registration order. |
| `Default` | The default connection, or `$null`. |
| `Resolve(connection)` | Returns `connection` after checking that it is an active connection of this product, or the default when `connection` is `$null`. |
| `Select(connection)` | Makes `connection` the default. |
| `Disconnect(connection)` | Disconnects `connection`. |

The product validates a candidate with its own API before registering it:

| Member of `AtlassianPS.Connection` | Purpose |
| --- | --- |
| `SetEndpoint(baseUri, siteUri, cloudId)` | Records the discovered API endpoint, browser site and Cloud ID. Call it before `SetValidationResult`. |
| `SetValidationResult(deploymentType, username)` | Records `Cloud`, `Server` or `Data Center` and the validated user. Registration requires it. |
| `GetAuthorizationHeader()` | Returns the Authorization header value, or `$null` for anonymous connections. |
| `GetRequestHeaders(destination)` | Returns a new case-insensitive hashtable of the custom headers for a request to the absolute URI `destination`. It is empty unless `destination` has the scheme, host and port of the URI passed to `NewCandidate`. |
| `GetWebSession()` | Returns the connection's web session. |
| `Dispose()` | Disconnects the connection, or discards an unregistered candidate. |

Both setters work only before registration.
Errors from these methods reach PowerShell wrapped in a MethodInvocationException; report the inner exception to users.
A product module only resolves a connection when the user supplied none or supplied one explicitly; an explicitly supplied `$null` is an error, not a request for the default.

### Supported flows

This module does not implement browser OAuth, SSO, refresh tokens or automatic token renewal.
Check the product module's help for endpoint discovery, scopes and deployment-specific support.

## SEE ALSO

[about_JiraPS_Authentication](https://atlassianps.org/docs/JiraPS/about/authentication.html)

[Get-AtlassianServerConfiguration](https://atlassianps.org/docs/AtlassianPS.Configuration/commands/Get-ServerConfiguration/)
