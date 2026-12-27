---
Module Name: AtlassianPS.Configuration
locale: en-US
schema: 2.0.0
layout: documentation
permalink: /docs/AtlassianPS.Configuration/about/connection-registry.html
---
# about_AtlassianPS_ConnectionRegistry

## SHORT DESCRIPTION

How product modules create, validate, resolve and disconnect live connections through AtlassianPS.Configuration.

## LONG DESCRIPTION

This topic is for authors of product modules such as JiraPS.
Users connect with the product's own commands, described in about_AtlassianPS_Authentication.

### Getting the registry

A product module reaches the connections of its product through `Get-AtlassianConnectionRegistry -Product <name>`.
Call it for each operation rather than caching the result, because reimporting AtlassianPS.Configuration replaces the registry.

### Registry members

The `AtlassianPS.ConnectionRegistry` returned has these members:

| Member | Purpose |
| --- | --- |
| `NewCandidate(name, uri, authenticationMode, emailAddress, credential, token)` | Validates the name, the endpoint and the authentication inputs, and returns an unregistered candidate. `authenticationMode` is `Credential`, `ApiToken`, `PersonalAccessToken` or `Anonymous`; pass `$null` for inputs the mode does not use. |
| `NewCandidate(name, uri, authenticationMode, emailAddress, credential, token, headers)` | The same, with the custom headers of a profile. The candidate validates and keeps its own copy of them. |
| `Register(candidate, makeDefault)` | Registers a validated candidate. The first registration of a product becomes its default. A candidate with the name, endpoint and user of an active connection replaces it, disconnects it and stays the default if it was. |
| `Find(name)` | Returns the connection with that name, or `$null`. An empty name throws. |
| `List()` | Returns the connections in registration order. |
| `Default` | The default connection, or `$null`. |
| `Resolve(connection)` | Returns `connection` after checking that it is an active connection of this product, or the default when `connection` is `$null`. |
| `Select(connection)` | Makes `connection` the default. |
| `Disconnect(connection)` | Disconnects `connection`. |

### Connection members

The product validates a candidate with its own API before registering it:

| Member of `AtlassianPS.Connection` | Purpose |
| --- | --- |
| `Uri` | The address passed to `NewCandidate`. Listings show it, because it is the address the user knows. |
| `BaseUri` | The address that requests go to. It is `Uri` unless `SetEndpoint` records another one, such as the Cloud API gateway. |
| `SetEndpoint(baseUri, siteUri, cloudId)` | Records the discovered API endpoint, browser site and Cloud ID. Call it before `SetValidationResult`. |
| `SetValidationResult(deploymentType, username)` | Records `Cloud`, `Server` or `Data Center` and the validated user. Registration requires it. |
| `AuthenticationUsername` | The email address or username that the user signed in with. `Username` is the validated user, which is an account ID on Cloud. |
| `GetSecret()` | Returns a SecureString copy of the token or password, or `$null` for anonymous connections. The caller disposes it. |
| `GetAuthorizationHeader()` | Returns the Authorization header value, or `$null` for anonymous connections. |
| `GetRequestHeaders(destination)` | Returns a new case-insensitive hashtable of the custom headers for a request to the absolute URI `destination`. It is empty unless `destination` has the scheme, host and port of the URI passed to `NewCandidate`. |
| `GetWebSession()` | Returns the connection's web session. |
| `Dispose()` | Disconnects the connection, or discards an unregistered candidate. |

A name in use for another endpoint fails in `NewCandidate`, before the product sends a request.
A name in use for another user fails in `Register`, because the user is known only after validation.

Both setters work only before registration.
The caller owns a candidate and its copied secret until `Register` succeeds, so it disposes a candidate that was not registered.
Errors from these methods reach PowerShell wrapped in a MethodInvocationException; report the inner exception to users.

### Saved credentials

`Save-AtlassianCredential` saves the credential of a registered connection.
When the user supplies no authentication, call `Get-AtlassianSavedCredential` with the product, the connection name and the address.
Always pass `-Uri`, so that a credential goes only to the address it was saved for.
Skip a result whose `Secret` is `$null`, because it cannot be decrypted.

Pass the `AuthenticationMode` of the result to `NewCandidate`.
For `Credential`, also pass a PSCredential made from `Username` and `Secret`.
For the token modes, pass `Username` as the email address and `Secret` as the token.

### Resolving a connection

A product module only resolves a connection when the user supplied none or supplied one explicitly.
An explicitly supplied `$null` is an error, not a request for the default.

## SEE ALSO

[Get-AtlassianConnectionRegistry](https://atlassianps.org/docs/AtlassianPS.Configuration/commands/Get-ConnectionRegistry/)

[about_AtlassianPS_Authentication](https://atlassianps.org/docs/AtlassianPS.Configuration/about/authentication.html)
