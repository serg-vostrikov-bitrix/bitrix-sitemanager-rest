# Proposal

## Why

The site runs 1C-Bitrix Site Manager, edition Business, without the `intranet`
module. The `rest` module installs its management pages (`/devops/`,
`/marketplace/`) only when `intranet` is present. Thus an administrator cannot
create local applications or webhooks in the user interface. Today an operator
must write PHP code for each local application and each webhook.

## What Changes

- Add a local Bitrix module `vsm.restadmin` in `local/modules/vsm.restadmin/`.
  The module installs and uninstalls from the standard module list.
- The module adds a "REST" section to the admin menu with three pages:
  incoming webhooks, outgoing webhooks and local applications.
- The incoming webhook pages and the outgoing webhook pages use the stock
  `rest` components `bitrix:rest.hook.ap.list`, `bitrix:rest.hook.ap.edit`,
  `bitrix:rest.hook.event.list` and `bitrix:rest.hook.event.edit`.
  These components show only the webhooks of the current user. The module
  keeps this behavior.
- The local application pages are new admin pages. They show a list of local
  applications and an edit form with these fields: name, handler URL,
  install URL, scopes and active flag. The form shows `client_id` and
  `client_secret`. The page deletes a local application.
- The module settings page (`/bitrix/admin/settings.php?mid=vsm.restadmin`)
  has a field for the authorization server URL. The field writes the stock
  option `rest` / `oauth_server`. No stock page shows this option today.
  Next to the field, the page shows a link to
  https://github.com/serg-vostrikov-bitrix/pocketauth24. A change of the URL
  does not reset the registration of the site on the old server.
- Only an administrator can open the pages.
- The repository keeps the module source in `local/modules/vsm.restadmin/`.
  `docker-compose.yml` mounts this directory into the `web` container.

## Capabilities

### New Capabilities

- `rest-admin/module`: install, uninstall, admin menu entry and access rules
  of the REST admin module.
- `rest-admin/webhooks`: admin pages for incoming and outgoing webhooks of the
  current user.
- `rest-admin/local-apps`: admin pages that list, create, edit and delete
  local REST applications.
- `rest-admin/auth-server`: module setting for the URL of the authorization
  server that the `rest` module uses.

### Modified Capabilities

None.

## Non-Goals

- Show or edit webhooks of other users.
- Open a local application in a frame, call its install handler from the
  page, or manage placements.
- Market applications, the `/devops/` public section and integrations
  (`rest.integration.*`).
- Reset or move the registration of the site and its local applications when
  the authorization server URL changes. The user chose "save the URL only".
- Fix the empty `LAST_ACTIVITY_DATE` field, which blocks OAuth tokens of users
  without recorded activity.

## Impact

- New code: `local/modules/vsm.restadmin/` (installer, admin pages, menu,
  language files).
- Changed file: `docker-compose.yml` (one new bind mount for `local/`).
- Dependency: the stock `rest` module 26.0.0 and its components and tables
  (`b_rest_app`, `b_rest_ap`, `b_rest_event`).
- External system: creating a local application or an outgoing webhook
  registers the site and the application on the configured authorization
  server. The default for this license is `https://oauth.bitrix24.tech`.
