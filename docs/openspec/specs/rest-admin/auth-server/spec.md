# rest-admin/auth-server Specification

## Purpose

Lets an administrator see and change the URL of the authorization server that
the `rest` module uses, for example to point the site to a self-hosted server.

## Requirements

### Requirement: Show the current authorization server
The module settings page SHALL show the authorization server URL that the
`rest` module uses now. If the stored option is empty, the page SHALL show the
default URL for the license region and mark it as the default.

#### Scenario: No stored URL
- **WHEN** the option `rest` / `oauth_server` is empty and the administrator opens the module settings page
- **THEN** the field is empty
- **AND** the page shows `https://oauth.bitrix24.tech` as the default URL in use

### Requirement: Change the authorization server URL
The administrator SHALL set the URL in the module settings page. On save, the
page SHALL write the value to the option `rest` / `oauth_server`. An empty
value SHALL clear the option, so the `rest` module uses the default URL. The
page SHALL reject a value that is not an absolute `http` or `https` URL.

#### Scenario: Save a new URL
- **WHEN** the administrator enters `https://auth.example.com` and saves
- **THEN** the option `rest` / `oauth_server` contains `https://auth.example.com`
- **AND** the next REST request of the site uses this URL as its authorization server

#### Scenario: Invalid URL
- **WHEN** the administrator enters `auth.example.com` without a scheme and saves
- **THEN** the page shows an error
- **AND** the stored option does not change

### Requirement: Save does not touch the registration
A change of the URL SHALL NOT reset the registration of the site and SHALL
NOT change local applications. The page SHALL show a warning about this
before the field.

#### Scenario: Registration stays after save
- **WHEN** the site is registered and the administrator saves a new URL
- **THEN** the site keeps its old registration data
- **AND** the page shows the warning that the old registration and the local applications belong to the old server

### Requirement: Link to a self-hosted server
The settings page SHALL show a link to
https://github.com/serg-vostrikov-bitrix/pocketauth24 next to the URL field.

#### Scenario: Link present
- **WHEN** the administrator opens the module settings page
- **THEN** the page shows the link to the pocketauth24 repository next to the URL field
