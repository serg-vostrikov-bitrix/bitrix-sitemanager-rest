# rest-admin/local-apps Specification

## Purpose

Lets an administrator create, edit and delete local REST applications from the
admin panel and read the OAuth credentials that the Bitrix authorization
server issues for them.

## Requirements

### Requirement: List local applications
The "Local applications" page SHALL list every local application of the site.
Each row SHALL show the name, the handler URL, the active flag and the
`client_id`. The list SHALL NOT show market applications.

#### Scenario: List shows local applications only
- **WHEN** the site has one local application and one market application and the administrator opens the page
- **THEN** the list shows the local application
- **AND** the list does not show the market application

### Requirement: Create a local application
The administrator SHALL create a local application with these fields: name
(required), handler URL (required, `http` or `https`), install URL
(optional), scopes (one or more) and active flag. The scope selector
SHALL offer only the scopes that the `rest` module reports for this site. After save, the site SHALL
register the application on the Bitrix authorization server.

#### Scenario: Create and receive credentials
- **WHEN** the administrator fills the required fields and saves the form
- **THEN** the edit page shows a `client_id` that starts with `local.`
- **AND** the edit page shows a non-empty `client_secret`

#### Scenario: Required field is empty
- **WHEN** the administrator saves the form with an empty name or an empty handler URL
- **THEN** the form shows an error that names the empty field
- **AND** the site does not create an application

#### Scenario: Authorization server is not available
- **WHEN** the administrator saves a new application and the site cannot reach the authorization server
- **THEN** the form shows an error that says the site did not get credentials

### Requirement: Edit a local application
The administrator SHALL change the name, the handler URL, the install URL,
the scopes and the active flag of a local application. The `client_id` and
the `client_secret` SHALL NOT change on edit.

#### Scenario: Change scopes
- **WHEN** the administrator adds a scope to an application and saves it
- **THEN** the edit page shows the new scope set
- **AND** the `client_id` is the same as before the edit

### Requirement: Delete a local application
The administrator SHALL delete a local application from the list after a
confirmation. After delete, the site SHALL reject REST calls with tokens of
this application.

#### Scenario: Deleted application loses access
- **WHEN** the administrator deletes a local application and confirms
- **THEN** the list does not show it
- **AND** a REST call with an access token of this application returns an authorization error
