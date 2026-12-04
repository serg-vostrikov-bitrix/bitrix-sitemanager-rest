---
archived-with: 2026-12-04-add-rest-admin-module
status: final
---
# Design

## Context

See proposal.md, section "Why". These facts from the current sources shape
the approach:

- The site runs from the Docker volume `site` (`/var/www/html`). The
  repository folder `src/` is a read-only snapshot. A bind mount of the whole
  site made the installer too slow on Windows.
- Bitrix loads modules from `/bitrix/modules/` and from `/local/modules/`.
  An admin page must exist as a file in `/bitrix/admin/`.
- The stock components `rest.hook.ap.list`, `rest.hook.ap.edit`,
  `rest.hook.event.list` and `rest.hook.event.edit` take the parameters
  `EDIT_URL_TPL` and `LIST_URL`. They filter data by the current user.
- The list templates open rows with `BX.SidePanel.Instance.emulateAnchorClick()`.
  If no slider rule matches the URL, this call reloads the page at the URL.
- `AppTable` handles the authorization server. On add with `STATUS = 'L'`, it
  gets `client_id` and `client_secret`. On delete, it removes the application
  from the server and clears its tokens and events.

## Goals / Non-Goals

**Goals:**

- Reuse the stock webhook components without changes.
- Keep all REST data writes in the stock `rest` classes (`AppTable`, the
  stock components). The module adds no tables.

**Non-Goals:**

- No automated test framework. The site has none, and the module has little
  own logic. Verification uses a scripted HTTP check (see Decision 8).

## Decisions

### 1. Module ID `vsm.restadmin` in `local/modules/`

Bitrix requires a partner module ID in the form `<vendor>.<name>`. The user
selected the vendor prefix `vsm`. `local/modules/` keeps the module outside the
core. Bitrix updates do not write to it.

Alternative: `/bitrix/modules/vsm.restadmin`. Rejected: this mixes own code
with the core.

### 2. Bind mount only the module directory

`docker-compose.yml` adds one mount:
`./local/modules/vsm.restadmin:/var/www/html/local/modules/vsm.restadmin`.
The directory has about 20 small files, so Windows bind mount speed is not a
problem.

Alternative: copy with `docker cp` after each change. Rejected: a developer
can forget the copy step, and the spec requires that an edit reaches the site.

### 3. Admin pages as stubs in `/bitrix/admin/`

The module keeps each page in `local/modules/vsm.restadmin/admin/`. The
installer copies one stub per page to `/bitrix/admin/vsm_restadmin_<page>.php`.
Each stub only includes the module file. Uninstall deletes the stubs. This is
the standard Bitrix pattern. The pages are:

| Stub | Purpose |
|---|---|
| `vsm_restadmin_hook_ap.php` | incoming webhooks: list, or edit when `ID` is in the query |
| `vsm_restadmin_hook_event.php` | outgoing webhooks: list, or edit when `ID` is in the query |
| `vsm_restadmin_app_list.php` | local applications: list and delete |
| `vsm_restadmin_app_edit.php` | local application: create and edit |

`ID=0` opens the create form. One page for list and edit keeps the number of
stubs low.

### 4. Webhook pages wrap the stock components

Each webhook page includes the admin prolog, then the stock component, then
the admin epilog. It passes:

- `EDIT_URL_TPL` = `/bitrix/admin/vsm_restadmin_hook_ap.php?lang=<lang>&ID=#id#`
- `LIST_URL` = `/bitrix/admin/vsm_restadmin_hook_ap.php?lang=<lang>`

The outgoing webhook page uses the same pattern. A toolbar button "Add" leads
to `ID=0`. The page loads the `sidepanel` extension, so the row click of the
list template works. The admin URL matches no slider rule, so the click
reloads the page at the edit URL.

Alternative: copy the component templates into the module. Rejected: copies
drift from the stock templates after a `rest` update.

### 5. Local application pages on `CAdminList` and `CAdminTabControl`

No stock component manages local applications outside `/devops/`. The list
page uses `CAdminList` over `AppTable` with filter `STATUS = 'L'`. The edit
page uses `CAdminTabControl`. Writes go through `AppTable::add()`,
`AppTable::update()` and `AppTable::delete()`, so the stock event handlers
talk to the authorization server.

- Create: `AppTable::add()` with `STATUS = 'L'`, `INSTALLED = 'Y'`,
  `USER_INSTALL = 'N'`, `MOBILE = 'N'`. If the returned row still has a
  `client_id` that starts with `no_client_id_`, the server did not answer.
  The page then deletes the row and shows the error.
- Before the first add, the page calls `OAuthService::register()` if the site
  is not registered. `AppTable` does not register the site by itself.
- Scope list: the page reads `\CRestUtil::getScopeList()`, which returns the
  scopes of the installed modules.
- Delete uses a POST with `check_bitrix_sessid()` and a JS confirmation.

Alternative: the `rest.integration.edit` component. Rejected: it builds
`/devops/` URLs and opens a slider. See the analysis in proposal.md.

### 6. Access check

Each admin page checks `$USER->IsAdmin()` after the admin prolog. If the
check fails, the page calls `$APPLICATION->AuthForm()` with the standard
"access denied" message. `menu.php` returns an empty menu for a
non-administrator.

Alternative: module rights (`GetGroupRight`). Rejected: the spec needs only
"administrator or not", and module rights add a settings tab nobody asked for.

### 7. Authorization server URL in the module `options.php`

The `rest` module reads the URL in this order:

1. The constant `BITRIX_OAUTH_URL`, if a file such as `dbconn.php` defines it.
2. The option `rest` / `oauth_server`
   (`AuthorizationServerUrlResolver::resolveByRegion()`).
3. The default for the license region: `https://oauth.bitrix24.tech` for
   `ru`, `by`, `kz` and other CIS regions, else `https://oauth.bitrix.info`.

The module adds `options.php`, which Bitrix opens at
`/bitrix/admin/settings.php?mid=vsm.restadmin`. The page writes the stock
option `rest` / `oauth_server` and stores no own copy. To show the value in
use, the page calls `(new AuthorizationServerProvider())->getCurrentAuthorizationUrl()`.
The `rest` module computes `BITRIX_OAUTH_URL` once per request in
`oauthservice.php`. After save, the page redirects (POST, then GET), so the
next request reads the new option. Validation uses
`filter_var($url, FILTER_VALIDATE_URL)` and a scheme check for `http` and
`https`.

On save, the page does not call `OAuthService::unregister()`. The user chose
this. The page shows a static warning above the field.

Alternative: a separate admin page under the "REST" menu. Rejected:
`options.php` is the standard place for module settings and needs no stub.

### 8. Verification by scripted HTTP check

A shell script logs in as the administrator with `curl`, opens each page and
posts each form. It then checks the REST behavior from the specs. Examples:
a new incoming webhook answers `profile` over HTTPS emulation, and a deleted
application token fails. The script reads credentials from
`secrets/admin.txt` and does not print them.

## Risks / Trade-offs

- [A `rest` update changes the parameters of the stock components] → The
  webhook pages break. Mitigation: the scripted HTTP check opens each page.
  Run it after each Bitrix update.
- [The admin layout shows the stock component grids with public styles] →
  The pages look different from other admin pages. Accepted: the user chose
  stock components over own ones.
- [The authorization server is not available on create] → The page shows an
  error and deletes the incomplete row (Decision 5).
- [The administrator changes the URL while the site is registered] → Tokens,
  events and local applications fail until someone resets the registration.
  Accepted by the user. The settings page shows a warning.
- [`dbconn.php` defines `BITRIX_OAUTH_URL`] → The option has no effect, and
  the page does not detect this. Accepted: the site does not define it today.
- [Incoming webhooks need HTTPS] → On `http://localhost:8080` the webhook URL
  that the page shows does not answer. Accepted and out of scope. The page
  shows the URL as the stock component builds it.

## Builder Calls

The user confirmed this design on 2026-12-04. These calls belong to the
builder:

- The module ships language files for `ru` and `en`.
- The HTTP check deletes every test object that it creates.

## Migration Plan

1. Add the bind mount and run `docker compose up -d web`.
2. Install `vsm.restadmin` from the module list.
3. Rollback: uninstall the module, then remove the mount. REST data stays.
