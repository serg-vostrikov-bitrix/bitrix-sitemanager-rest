# Brainstorm Summary

- Change: add-rest-admin-module
- Date: 2026-12-04
- Status: confirmed by the user on 2026-12-04

## Confirmed Technical Approach

Keep the 8 Open-stage decisions in design.md unchanged:

1. Module `vsm.restadmin` in `local/modules/`.
2. Bind mount of the module directory only.
3. Four admin stubs in `/bitrix/admin/`, copied by the installer.
4. Webhook pages wrap the stock `rest.hook.*` components with admin URLs.
5. Local application pages on `CAdminList` and `CAdminTabControl` over `AppTable`.
6. Access check with `$USER->IsAdmin()`.
7. Authorization server URL in `options.php`, option `rest` / `oauth_server`, POST then redirect, no registration reset.
8. Verification by a curl HTTP check script.

Additions for Build (builder calls):

- Language files: `ru` and `en`.
- The HTTP check removes every test object it creates.

## Key Tradeoffs and Risks

- Stock components look like public pages inside the admin layout.
- A `rest` update can change component parameters; the HTTP check detects it.
- URL change without registration reset breaks tokens until a manual reset.
- A `BITRIX_OAUTH_URL` constant in `dbconn.php` is not detected.

## Test Strategy

One bash script `tests/http-check.sh` with curl and a cookie jar. REST effects are checked through `/rest/` calls and PHP CLI with HTTPS emulation inside the `bitrix-web` container.

## Spec Patch

None.
