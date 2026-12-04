# rest-admin/webhooks Specification

## Purpose

Lets an administrator create, edit and delete their own incoming and outgoing
REST webhooks from the admin panel, on a site without the `intranet` module.

## Requirements

### Requirement: List incoming webhooks
The "Incoming webhooks" page SHALL list the incoming webhooks of the current
user. The page SHALL NOT list webhooks of other users.

#### Scenario: Only own webhooks
- **WHEN** user A and user B each have one incoming webhook and administrator A opens the page
- **THEN** the list shows the webhook of user A
- **AND** the list does not show the webhook of user B

### Requirement: Create and edit an incoming webhook
The administrator SHALL create an incoming webhook with a title, a comment and
a set of scopes. After save, the page SHALL show the webhook URL in the form
`<site>/rest/<user id>/<secret>/`. The administrator SHALL change the title,
the comment and the scopes of an existing webhook.

#### Scenario: Create a webhook and call REST
- **WHEN** the administrator creates an incoming webhook with the scope `user` and saves it
- **THEN** the page shows the webhook URL
- **AND** an HTTPS call of `profile` through this URL returns the profile of the administrator

### Requirement: Delete an incoming webhook
The administrator SHALL delete an incoming webhook from the list. After
delete, a REST call through its URL SHALL fail.

#### Scenario: Deleted webhook stops working
- **WHEN** the administrator deletes an incoming webhook
- **THEN** the list does not show it
- **AND** a REST call through its URL returns an authorization error

### Requirement: Manage outgoing webhooks
The "Outgoing webhooks" page SHALL list, create, edit and delete the outgoing
webhooks of the current user. An outgoing webhook binds one REST event to one
handler URL. The page SHALL show the application token of the webhook.

#### Scenario: Create an outgoing webhook
- **WHEN** the administrator creates an outgoing webhook with an event and a handler URL and saves it
- **THEN** the list shows the new webhook with its event and handler URL
- **AND** the edit page shows its application token

#### Scenario: Delete an outgoing webhook
- **WHEN** the administrator deletes an outgoing webhook
- **THEN** the list does not show it
- **AND** the site no longer queues this event for its handler URL

### Requirement: Links stay inside the admin panel
Every link and every redirect on the webhook pages SHALL lead to a page of
the admin panel. No link SHALL lead to `/marketplace/` or `/devops/`.

#### Scenario: Save redirects back to the admin list
- **WHEN** the administrator saves a webhook form
- **THEN** the browser opens a page under `/bitrix/admin/`
