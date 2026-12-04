# 1C-Bitrix: Site Manager (Business) in Docker

Local install of 1C-Bitrix Site Manager, edition Business, version 26.150.0.

## Layout

| Path | What it is |
|---|---|
| `business_encode.zip` | Original distribution |
| `docker-compose.yml`, `docker/` | PHP 8.2 + Apache and MySQL 8.0 |
| `secrets/bitrix_license_key.txt` | License key (not for git) |
| `secrets/admin.txt` | Admin login and password (not for git) |
| `src/` | Read-only snapshot of the installed site code, for browsing sources |

The running site lives in the Docker volume `site` (`/var/www/html`), not in `src/`.
A Windows bind mount made the installer too slow, so code runs from a Linux volume.
Refresh the snapshot after updates: `docker cp bitrix-web:/var/www/html/. src/`.

## Run

```
docker compose up -d
```

- Site: http://localhost:8080/
- Admin: http://localhost:8080/bitrix/admin/ (credentials in `secrets/admin.txt`)
- MySQL: `localhost:3307`, database `bitrix`, user `bitrix` / `bitrix` (root / `root`)

## REST administration module

The module source is in `local/modules/vsm.restadmin/`. Docker Compose mounts this folder at `/var/www/html/local/modules/vsm.restadmin` in the `web` container.

Run `docker compose up -d web` after you add or change the mount. Install the module from `/bitrix/admin/partner_modules.php`.

Run the HTTP check from Git Bash with `local/modules/vsm.restadmin/tests/http-check.sh`.

CI checks PHP and shell syntax on every pull request to `main`. CI does not run the HTTP check, because it needs a licensed Bitrix install. Run the HTTP check locally before you merge.

## Sources

The copy is registered with the key from `secrets/bitrix_license_key.txt`, and sources
were requested for all 47 modules through the update system
(`/bitrix/admin/update_system.php`). The distribution already ships open source code;
only 13 licensing and protection files stay encoded (for example `main/include.php`,
`main/classes/general/update_client.php`, `main/lib/license.php`,
`main/lib/security/w/*`, `main/install/wizard/wizard.php`, `landing/lib/mutator.php`).
