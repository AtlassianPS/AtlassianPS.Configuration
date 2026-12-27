# Change Log

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](http://keepachangelog.com/),
and this project adheres to [Semantic Versioning](http://semver.org/).

## Unreleased

### Added

* Named in-memory connections for product modules, one `AtlassianPS.ConnectionRegistry` per product, returned by `Get-AtlassianConnectionRegistry`.
  Users manage connections through the product's own commands, such as `Connect-Jira`.
  Disconnecting also clears the headers and cookies of the connection's web session.
  The first connection of a product becomes its default; the deployment type is `Cloud`, `Server` or `Data Center` for every product.
  Connecting again with the name, endpoint and user of an active connection replaces it; a name in use for another endpoint or user is an error.
  The `Uri` of a connection is the address the user connected to, on Cloud and Data Center alike, and listings show it.
  A connection made with a profile's custom headers returns them from `GetRequestHeaders()` only for requests to the scheme, host and port of the profile's endpoint.
* `Save-AtlassianCredential`, `Get-AtlassianSavedCredential` and `Remove-AtlassianSavedCredential` keep credentials of connections for later sessions in `~/.atlassianps/credentials.psd1`, separate from the settings.
  Nothing is saved unless you ask for it.
  The secret is encrypted on Windows; on Linux and macOS, only your user account can open the file.
* Verbose parameter traces use the same private redaction helper as debug traces.
* `about_AtlassianPS_Authentication` walks users through signing in, passing secrets, saving profiles, choosing a connection and routing headers, with diagrams.
* `about_AtlassianPS_ConnectionRegistry` describes the registry and connection members for authors of product modules.

### Changed

* Settings are saved in `~/.atlassianps/config.psd1` on every platform.
  To keep your saved servers and settings, move the file of an earlier version once, before you import the module:

  Windows:

  ```powershell
  $null = New-Item "$env:UserProfile/.atlassianps" -ItemType Directory -Force
  Move-Item "$env:AppData/powershell/AtlassianPS/AtlassianPS.Configuration/Configuration.psd1" "$env:UserProfile/.atlassianps/config.psd1"
  ```

  Linux and macOS:

  ```powershell
  $null = New-Item ~/.atlassianps -ItemType Directory -Force
  Move-Item ~/.local/share/powershell/AtlassianPS/AtlassianPS.Configuration/Configuration.psd1 ~/.atlassianps/config.psd1
  ```

  On Linux and macOS, use the first folder in `$env:XDG_CONFIG_DIRS` instead of `~/.local/share` if the variable is set.
* Build and tests use disposable Configuration storage and preserve user profiles.
* Server profiles hold only `Id`, `Name`, `Uri`, `Type` and custom `Headers`.
  `-Headers` of `Add-AtlassianServerConfiguration` and `Set-AtlassianServerConfiguration` rejects headers that carry or may carry credentials, such as `Authorization`, `Cookie` or `X-API-Key`, headers the HTTP client manages, such as `Host` or `Content-Length`, and malformed names or values.
  Profiles saved with such headers still load without them.
* `Set-AtlassianServerConfiguration -Headers` replaces the headers, `@{}` removes them, and changing the scheme, host or port of `-Uri` without `-Headers` removes them.
* `Add-AtlassianServerConfiguration` and `Set-AtlassianServerConfiguration` accept only HTTP(S) endpoints without user information, query strings and fragments.
  Configuration strips those parts from legacy profiles on load and updates the file on the next save.
* The server profile table shows the `Id` that `Set-AtlassianServerConfiguration` needs.
* Debug parameter traces redact authentication and request payloads; breadcrumbs follow calls across modules.
* Explicit `-Verbose:$false` suppresses output in verbose-enabled callers and skips parameter formatting.
* Debug and verbose parameter traces redact network-relative URI inputs.
* Debug and verbose parameter traces write one line per parameter and list the valid header names of `-Headers`; only `Accept` and `Content-Type` show their values.
* Debug and verbose parameter traces name the parameter set of a caller that has more than one, and show enum values, such as the HTTP method, instead of their type name.
* Adopt the shared alpha/beta release route with optional source branch selection, exact candidate validation, and explicit major authorization.
* Migrated build and test tooling to AtlassianPS.Standards 0.5.0 and Pester 6, with the Pester version pinned in `Tools/build.requirements.psd1` (AtlassianPS/AtlassianPS#12, @lipkau).

### Removed

* The dependency on the third-party modules `Configuration` and `Metadata`.
  Settings files keep their format.
  A settings file can hold only values: `Join-Path`, `Split-Path`, `ConvertFrom-StringData` and variables such as `$PSScriptRoot` in a file edited by hand are errors.
* The additional settings files, by default in `%ProgramData%` and `%LocalAppData%` on Windows, and `/etc/xdg` and `~/.config` on Linux and macOS.
  The module reads only the file it saves to.
* The `-Session` parameter of `Add-AtlassianServerConfiguration` and `Set-AtlassianServerConfiguration`, and the `Session` and `Certificate` properties of `AtlassianPS.ServerData`.
  Supply authentication when connecting with the product module.

### Fixed

* Server profiles preserve header names such as `Keys`, numeric strings and names containing apostrophes across sessions.
* A settings file with damaged credentials or secure strings stops the import; before, the next save replaced the damaged values.
* A value that cannot be loaded again, such as an empty secure string, stops the save; the settings file and the setting keep their previous values.
* Servers saved under other settings than `ServerList` lose the user information, query and fragment of their URI too.
* Names with typographic (curly) quotes, and user names with `$`, no longer make the settings file unreadable.
* Lists inside lists keep their structure.
* Failed profile saves leave the active server list unchanged so you can retry the operation.
* Debug and verbose messages name the calling function of another module without `-Cmdlet $PSCmdlet`.
* Debug and verbose messages honor the calling command's switches across module boundaries.
  `Write-AtlassianDebugMessage` accepts its caller's `$PSCmdlet` as the second positional argument.
* `Add-AtlassianServerConfiguration` and `Set-AtlassianServerConfiguration` no longer repeat a rejected URL, which may contain credentials, in their error messages.

## v0.3.0-alpha0002 - integration candidate

### Changed

* Debug parameter traces redact authentication and request payloads; breadcrumbs follow calls across modules.
* Saved and exported profiles support non-secret endpoint settings.

## v0.3.0-alpha0001 - integration candidate

### Added

* Experimental shared connection runtime and portable profiles for JiraPS integration.

## v0.2.10 - 2026-08-29

### Changed

* Update build dependencies safely (#43, @lipkau)

## v0.2.9 - 2026-08-24

### Changed

* Standardized lint and unit test execution on Pester 5.9.x, using 5.9.0 as the clean-install baseline and 5.9.999 as the upper compatibility bound (#42, @lipkau).

## v0.2.8 - 2026-08-24

* Delegate releases to Standards (#41, @lipkau)

## v0.2.7 - 2026-08-21

* Fixed automatic publishing to install the tested module's declared dependencies before calling `Publish-Module`. `v0.2.6` was not published; its changes are included in this release.

## v0.2.6 - 2026-08-21

### Improvements

- Added `-WhatIf` and `-Confirm` support to mutating configuration and server configuration commands.
- Migrated `Tools/setup.ps1` to shared `AtlassianPS.Standards` bootstrap/dependency commands with synchronized ScriptAnalyzer settings.
- Migrated `Tools/update.dependencies.ps1` to shared `AtlassianPS.Standards\Update-AtlassianPSDependencyReference` with `ShouldProcess` and fail-fast behavior.
- Aligned workflow and build dependencies with `AtlassianPS.Standards` `0.1.15`.
- Added regression coverage for setup/update delegation and cross-surface standards version consistency.
- Aligned release artifact creation and validation with shared `AtlassianPS.Standards` helpers.
- Made `CHANGELOG.md` the release-notes source for both PSGallery metadata and GitHub releases.
- Removed smoke and placeholder integration test surfaces to keep this repository focused on unit/build validation.
- Kept normal builds version-neutral while release metadata commits stamp the planned source version.

### Changed

- Added a dedicated shared runtime helper surface in `Public/SharedRuntime` and `Private/SharedRuntime`.
- Added `Write-VerboseMessage` as a public shared runtime helper for formatted verbose output without shadowing PowerShell's built-in `Write-Verbose`.
- Moved shared runtime helper implementations from `AtlassianPS.Standards` into `AtlassianPS.Configuration` to keep standards tooling-focused.

### Fixed

- Preserved in-memory server sessions while exporting sanitized configuration.
- Fixed server add/remove/update edge cases around duplicate names, pipeline input, URI validation, and empty server lists.
- Protected the internal `ServerList` key from generic configuration mutation while keeping `Message` configurable.
- Corrected first-use and command documentation for server configuration commands.
* Added automatic releases for reviewed contributor pull requests using the exact module artifact validated by CI.

## v0.2.5 - 2019-03-06

### Fixed

- Fixed test certificate generation behavior when certificate generation is available.

## 0.2 - 2018-10-03

### Changed

- Configuration is now persisted to disk with every change to it.

### Removed

- `Export-Configuration`

## 0.1 - 2018-07-17

This is a **Pre-Release**

This version the first pre-release version.
This release enables the development of the first integrations with other
modules.
Once the modules successfully implement this, it will be released with version
1.0.

<!-- Template
## x.x - YYYY-MM-DD

### FEATURES

### IMPROVEMENTS

### BUG FIXES
-->
