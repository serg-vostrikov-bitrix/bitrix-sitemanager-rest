---
change: add-rest-admin-module
design-doc: docs/openspec/changes/add-rest-admin-module/design.md
base-ref: none (the project is not a git repository)
archived-with: 2026-12-04-add-rest-admin-module
---

# Plan: add-rest-admin-module

<!-- comet-task-authority: docs/openspec/changes/add-rest-admin-module/tasks.md -->

Configuration: autonomous, TDD, review standard. A GPT Luna subagent
(`gpt-6-luna`) writes all code and checks. The main session reviews each
work package and runs the HTTP check.

## Shared Rules for Every Package

- Module root: `local/modules/vsm.restadmin/` in the repository.
- Language: code, comments and lang keys in English. Lang files `ru` and `en`.
- TDD: first add the check step to `tests/http-check.sh`, run it, and record
  the failure (RED). Then implement and run it again (GREEN).
- The HTTP check reads `secrets/admin.txt` (`login=`, `password=`, `url=`).
  It never prints these values.
- The HTTP check runs REST and data checks through
  `docker exec -u www-data bitrix-web php` with HTTPS emulation where needed.
- The HTTP check deletes every test object that it creates, including a
  temporary non-administrator user.
- Negative checks assert the reason, not only the failure:
  - Access denial: the temporary non-administrator is in a group with admin
    panel access (main module right `R` or higher). Thus only the module
    `IsAdmin()` check can deny the page.
  - Invalid input: the check asserts the error text and that the stored
    value did not change.
  - "Local only" list: the check inserts one non-local `b_rest_app` row
    (`STATUS` other than `L`) as a fixture, then deletes it.
- One-off setup checks (mount visibility, README commands) run once by
  hand during review. They are not steps of `tests/http-check.sh`.
- Do not touch containers whose names start with `b24-`.
- In Git Bash, set `MSYS_NO_PATHCONV=1` before `docker exec`.

## Work Package A: skeleton, mount, menu, base check

<!-- comet-task-ref:5da5143a-e11f-440a-a9ba-be602d81c7ee -->
<!-- comet-task-ref:852e7ad3-4575-4fe2-94f6-d66eb9371087 -->
<!-- comet-task-ref:8809ef76-6db0-40b1-a57c-0ba7affa2021 -->
<!-- comet-task-ref:37bce769-7852-4b10-8b07-6f39eecddd22 -->
<!-- comet-task-ref:7d739a94-47f4-4f2c-a454-75b1613dba10 -->

Tasks 1.1 to 1.5. Design decisions 1, 2, 3 and 6. Menu items point to the
four stubs; the stub files exist but may show a placeholder until packages
B and C. Acceptance: install and uninstall from the module list, menu for
the administrator only, access denial for a non-administrator, a repository
edit visible in the container. Effort: medium.

## Work Package B: webhook pages

<!-- comet-task-ref:df905217-3e5f-4c8c-9b08-c269598a72aa -->
<!-- comet-task-ref:ad1c5e01-d38b-431a-8ca5-cf310c6e10d2 -->
<!-- comet-task-ref:9997d7e9-e6f3-4213-a7fe-0344177c7462 -->

Tasks 2.1 to 2.3. Design decision 4. Spec `rest-admin/webhooks`. Depends
on A. Effort: medium.

## Work Package C: local application pages

<!-- comet-task-ref:9dbad6bb-5ddd-4827-aadf-6d22f06419ab -->
<!-- comet-task-ref:4d036d9c-c481-4fe2-a693-515576d9a2f2 -->

Tasks 3.1 and 3.2. Design decision 5. Spec `rest-admin/local-apps`.
Depends on A. Effort: medium. Risk: this package talks to the external
authorization server. Independent review is required.

## Work Package D: authorization server setting

<!-- comet-task-ref:8a31f563-1cf3-4acb-ade0-91ca5d73a68b -->

Task 4.1. Design decision 7. Spec `rest-admin/auth-server`. Depends on A.
Effort: low. The check also confirms through PHP CLI that
`AuthorizationServerProvider` returns the saved URL in a new process.

## Work Package E: integration check

<!-- comet-task-ref:30441117-b36c-4b05-80db-515bb076d724 -->

Task 5.1. The main session runs the full check, then uninstall and the
REST call after uninstall. Depends on B, C and D.

## Order

A, then B, C and D one after another (they share `tests/http-check.sh` and
the lang files), then E. Rollback: uninstall the module and remove the mount.
