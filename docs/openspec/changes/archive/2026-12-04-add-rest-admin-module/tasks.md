# Tasks

## 1. Module skeleton and mount

- [x] 1.1 Create `local/modules/vsm.restadmin/` with `install/index.php`, `install/version.php`, `include.php` and `lang/ru` and `lang/en` files. The installer stops with an error if `rest` is not installed. Verify: the module list shows `vsm.restadmin`, and install and uninstall succeed. <!-- comet-task:5da5143a-e11f-440a-a9ba-be602d81c7ee -->
- [x] 1.2 Add the bind mount `./local/modules/vsm.restadmin:/var/www/html/local/modules/vsm.restadmin` to `docker-compose.yml` and recreate the `web` container. Verify: a change in a repository file shows in the container at once. <!-- comet-task:852e7ad3-4575-4fe2-94f6-d66eb9371087 -->
- [x] 1.3 Add `admin/menu.php` with the "REST" section and three items, shown only to administrators. The installer copies the page stubs to `/bitrix/admin/`, and uninstall deletes them. Verify: the menu shows the section for the administrator and hides it for a non-administrator. <!-- comet-task:8809ef76-6db0-40b1-a57c-0ba7affa2021 -->
- [x] 1.4 Create the scripted HTTP check `local/modules/vsm.restadmin/tests/http-check.sh`. It logs in as the administrator from `secrets/admin.txt` without printing the credentials. It checks install state, menu and access denial for a non-administrator. Verify: the script passes. <!-- comet-task:37bce769-7852-4b10-8b07-6f39eecddd22 -->
- [x] 1.5 Update `README.md` with the module path, the mount and the command that runs the HTTP check. Verify: the README commands run as written. <!-- comet-task:7d739a94-47f4-4f2c-a454-75b1613dba10 -->

## 2. Webhook pages

- [x] 2.1 Add the page `vsm_restadmin_hook_ap.php` that wraps `bitrix:rest.hook.ap.list` and `bitrix:rest.hook.ap.edit` with admin URLs, an "Add" toolbar button and the `sidepanel` extension. Verify: the HTTP check creates, edits and deletes an incoming webhook. A created webhook answers `profile` with HTTPS emulation, and a deleted webhook fails. <!-- comet-task:df905217-3e5f-4c8c-9b08-c269598a72aa -->
- [x] 2.2 Add the page `vsm_restadmin_hook_event.php` that wraps `bitrix:rest.hook.event.list` and `bitrix:rest.hook.event.edit` in the same way. Verify: the HTTP check creates an outgoing webhook, reads its application token and deletes it. <!-- comet-task:ad1c5e01-d38b-431a-8ca5-cf310c6e10d2 -->
- [x] 2.3 Extend the HTTP check: no link or redirect on the webhook pages leads to `/marketplace/` or `/devops/`. Verify: the script passes. <!-- comet-task:9997d7e9-e6f3-4213-a7fe-0344177c7462 -->

## 3. Local application pages

- [x] 3.1 Add the page `vsm_restadmin_app_list.php` on `CAdminList` over `AppTable` with filter `STATUS = 'L'`. Delete uses POST with session check and JS confirmation. Verify: the HTTP check sees only local applications and deletes one. A token of the deleted application then fails. <!-- comet-task:9dbad6bb-5ddd-4827-aadf-6d22f06419ab -->
- [x] 3.2 Add the page `vsm_restadmin_app_edit.php` on `CAdminTabControl` with name, handler URL, install URL, scopes from `\CRestUtil::getScopeList()` and active flag. The page registers the site if needed, creates through `AppTable::add()`, and removes the row if the server gave no credentials. Verify: the HTTP check creates an application with a `local.` `client_id`, edits its scopes without a `client_id` change, and gets a field error for an empty name. <!-- comet-task:4d036d9c-c481-4fe2-a693-515576d9a2f2 -->

## 4. Authorization server setting

- [x] 4.1 Add `options.php` with lang `ru` and `en` files. The page shows the URL field for the option `rest` / `oauth_server`, the URL in use from `AuthorizationServerProvider`, a default mark, the registration warning and the link https://github.com/serg-vostrikov-bitrix/pocketauth24. Save validates the URL, writes or clears the option, and redirects. Save does not call `OAuthService::unregister()`. Verify: the HTTP check sees the default `https://oauth.bitrix24.tech`, saves `https://auth.example.com`, gets an error for `auth.example.com`, sees the link, and confirms that the option `rest` / `client_id` does not change. The check then clears the option. <!-- comet-task:8a31f563-1cf3-4acb-ade0-91ca5d73a68b -->

## 5. Integration check

- [x] 5.1 Run the full HTTP check on a clean install, then uninstall the module and confirm that the existing applications and webhooks still answer REST calls. Verify: the script passes, and a REST call after uninstall succeeds. <!-- comet-task:30441117-b36c-4b05-80db-515bb076d724 -->

## Workflow follow-up

- Archive the change after the review requirements are satisfied.
