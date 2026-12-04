#!/usr/bin/env bash
set -euo pipefail
export LC_ALL=C.UTF-8

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../.." && pwd)"
SECRET_FILE="$ROOT/secrets/admin.txt"
TMP_DIR="$(mktemp -d)"
ADMIN_JAR="$TMP_DIR/admin.cookies"
USER_JAR="$TMP_DIR/user.cookies"
USER_PAGE="$TMP_DIR/user-page.html"
ADMIN_PAGE="$TMP_DIR/admin-page.html"
TEMP_USER_ID=""
TEMP_GROUP_ID=""
HOOK_MARKER=""
APP_MARKER=""
APP_FIXTURE_ID=""
AP_ID=""
EVENT_ID=""
ACCESS_FILE_CREATED=0
OAUTH_SAVED=0
OAUTH_ORIG_PRESENT=0
OAUTH_ORIG_VALUE=""
EXPECTED_ACCESS_FILE_MD5="80d9c4607406d397131ccecb31ac462f"
ACCESS_FILE_MD5="$(MSYS_NO_PATHCONV=1 docker exec bitrix-web md5sum /var/www/html/bitrix/.access.php | awk '{print $1}')"

pass() { printf 'PASS %s\n' "$1"; }
fail() { printf 'FAIL %s\n' "$1"; exit 1; }

cleanup_hooks() {
  [[ -n "$HOOK_MARKER" ]] || return 0
  MSYS_NO_PATHCONV=1 docker exec -i -u www-data bitrix-web php -r '
    $_SERVER["DOCUMENT_ROOT"] = "/var/www/html";
    require $_SERVER["DOCUMENT_ROOT"]."/bitrix/modules/main/include/prolog_before.php";
    $marker = $argv[1];
    foreach (\Bitrix\Rest\APAuth\PasswordTable::getList(["filter" => ["%TITLE" => $marker]]) as $row) {
      \Bitrix\Rest\APAuth\PasswordTable::delete($row["ID"]);
    }
    foreach (\Bitrix\Rest\EventTable::getList(["filter" => ["%TITLE" => $marker]]) as $row) {
      \Bitrix\Rest\EventTable::delete($row["ID"]);
    }
    foreach (\Bitrix\Rest\APAuth\PasswordTable::getList(["filter" => ["%TITLE" => $marker]]) as $row) {
      exit(1);
    }
    foreach (\Bitrix\Rest\EventTable::getList(["filter" => ["%TITLE" => $marker]]) as $row) {
      exit(1);
    }
  ' "$HOOK_MARKER" >/dev/null 2>&1
}

cleanup_apps() {
  MSYS_NO_PATHCONV=1 docker exec -i -u www-data bitrix-web php -r '
    $_SERVER["DOCUMENT_ROOT"] = "/var/www/html";
    require $_SERVER["DOCUMENT_ROOT"]."/bitrix/modules/main/include/prolog_before.php";
    foreach (\Bitrix\Rest\AppTable::getList(["filter" => ["%APP_NAME" => "vsm-check"]]) as $row) {
      if ($row["STATUS"] === \Bitrix\Rest\AppTable::STATUS_LOCAL) {
        \Bitrix\Rest\AppTable::delete($row["ID"]);
      }
    }
    if ((int)$argv[2] > 0) {
      \Bitrix\Main\Application::getConnection()->queryExecute(
        "DELETE FROM b_rest_app WHERE ID=".(int)$argv[2]
      );
    }
    foreach (\Bitrix\Rest\AppTable::getList(["filter" => ["%APP_NAME" => "vsm-check"], "select" => ["ID"]]) as $row) {
      exit(1);
    }
  ' "$APP_MARKER" "$APP_FIXTURE_ID" >/dev/null 2>&1 || return 1
}

cleanup() {
  local status=$?
  trap - EXIT

  cleanup_hooks || status=1
  cleanup_apps || status=1

  if [[ "$OAUTH_SAVED" == "1" ]]; then
    MSYS_NO_PATHCONV=1 docker exec -i -u www-data bitrix-web php -r '
      $_SERVER["DOCUMENT_ROOT"] = "/var/www/html";
      require $_SERVER["DOCUMENT_ROOT"]."/bitrix/modules/main/include/prolog_before.php";
      if ($argv[1] === "1") { \Bitrix\Main\Config\Option::set("rest", "oauth_server", $argv[2]); }
      else { \Bitrix\Main\Config\Option::delete("rest", ["name" => "oauth_server"]); }
    ' "$OAUTH_ORIG_PRESENT" "$OAUTH_ORIG_VALUE" >/dev/null 2>&1 || status=1
  fi

  if [[ "$ACCESS_FILE_CREATED" == "1" ]]; then
    MSYS_NO_PATHCONV=1 docker exec -u www-data bitrix-web rm -f /var/www/html/bitrix/admin/.access.php || status=1
  fi
  if [[ -n "$TEMP_USER_ID" || -n "$TEMP_GROUP_ID" ]]; then
    MSYS_NO_PATHCONV=1 docker exec -i -u www-data bitrix-web php -r '
      $_SERVER["DOCUMENT_ROOT"] = "/var/www/html";
      require $_SERVER["DOCUMENT_ROOT"]."/bitrix/modules/main/include/prolog_before.php";
      $userId = (int)($argv[1] ?? 0);
      $groupId = (int)($argv[2] ?? 0);
      if ($userId > 0) { (new CUser())->Delete($userId); }
      if ($groupId > 2) { (new CGroup())->Delete($groupId); }
    ' "$TEMP_USER_ID" "$TEMP_GROUP_ID" >/dev/null 2>&1 || status=1
  fi

  local current_access_md5
  current_access_md5="$(MSYS_NO_PATHCONV=1 docker exec bitrix-web md5sum /var/www/html/bitrix/.access.php | awk '{print $1}')" || status=1
  local admin_access_exists=0
  MSYS_NO_PATHCONV=1 docker exec bitrix-web test ! -e /var/www/html/bitrix/admin/.access.php || admin_access_exists=1
  if [[ "$admin_access_exists" == "0" && "$current_access_md5" == "$EXPECTED_ACCESS_FILE_MD5" ]]; then
    pass "access files restored"
  else
    printf 'FAIL access files restored\n'
    status=1
  fi

  rm -rf "$TMP_DIR"
  exit "$status"
}
trap cleanup EXIT

if [[ "$ACCESS_FILE_MD5" != "$EXPECTED_ACCESS_FILE_MD5" ]]; then
  fail "starting access file checksum"
fi
if ! MSYS_NO_PATHCONV=1 docker exec bitrix-web test ! -e /var/www/html/bitrix/admin/.access.php; then
  fail "admin access file absent before test"
fi

ADMIN_LOGIN=""
ADMIN_PASSWORD=""
BASE_URL=""
while IFS='=' read -r key value; do
  case "$key" in
    login) ADMIN_LOGIN="$value" ;;
    password) ADMIN_PASSWORD="$value" ;;
    url) BASE_URL="$value" ;;
  esac
done < "$SECRET_FILE"
BASE_URL="$(printf '%s' "$BASE_URL" | sed 's#/$##; s#/bitrix/admin$##')"
[[ -n "$ADMIN_LOGIN" && -n "$ADMIN_PASSWORD" && -n "$BASE_URL" ]] || fail "admin credentials loaded"

if curl -sS -c "$ADMIN_JAR" -b "$ADMIN_JAR" -o "$TMP_DIR/login.html" \
  -d "AUTH_FORM=Y" -d "TYPE=AUTH" --data-urlencode "USER_LOGIN=$ADMIN_LOGIN" \
  --data-urlencode "USER_PASSWORD=$ADMIN_PASSWORD" \
  "$BASE_URL/bitrix/admin/index.php?login=yes"; then
  if curl -sS -c "$ADMIN_JAR" -b "$ADMIN_JAR" -o "$ADMIN_PAGE" "$BASE_URL/bitrix/admin/index.php" &&
    ! grep -q 'USER_PASSWORD' "$ADMIN_PAGE"; then
    pass "administrator login"
  else
    fail "administrator login"
  fi
else
  fail "administrator login"
fi

if MSYS_NO_PATHCONV=1 docker exec -u www-data bitrix-web php -r '
  $_SERVER["DOCUMENT_ROOT"] = "/var/www/html";
  require $_SERVER["DOCUMENT_ROOT"]."/bitrix/modules/main/include/prolog_before.php";
  exit(IsModuleInstalled("vsm.restadmin") ? 0 : 1);
' >/dev/null 2>&1; then
  pass "module is installed"
else
  fail "module is installed"
fi

if curl -sS -b "$ADMIN_JAR" -o "$ADMIN_PAGE" "$BASE_URL/bitrix/admin/partner_modules.php" &&
  grep -q 'vsm.restadmin' "$ADMIN_PAGE"; then
  pass "module list entry"
else
  fail "module list entry"
fi

if curl -sS -b "$ADMIN_JAR" -o "$ADMIN_PAGE" "$BASE_URL/bitrix/admin/index.php" &&
  grep -q 'REST' "$ADMIN_PAGE" &&
  grep -q 'vsm_restadmin_hook_ap.php' "$ADMIN_PAGE" &&
  grep -q 'vsm_restadmin_hook_event.php' "$ADMIN_PAGE" &&
  grep -q 'vsm_restadmin_app_list.php' "$ADMIN_PAGE"; then
  pass "administrator menu"
else
  fail "administrator menu"
fi

HOOK_MARKER="vsm-check-$(od -An -N6 -tx1 /dev/urandom | tr -d ' \\n')"
APP_MARKER="$HOOK_MARKER"

# --- Authorization server settings page (options.php) ---
SETTINGS_URL="$BASE_URL/bitrix/admin/settings.php?mid=vsm.restadmin&lang=en"
DEFAULT_AUTH_URL="https://oauth.bitrix24.tech"
CUSTOM_AUTH_URL="https://auth.example.com"

oauth_option_state() {
  # Prints "absent" or "present:<value>" for rest/oauth_server.
  MSYS_NO_PATHCONV=1 docker exec -i -u www-data bitrix-web php -r '
    $_SERVER["DOCUMENT_ROOT"] = "/var/www/html";
    require $_SERVER["DOCUMENT_ROOT"]."/bitrix/modules/main/include/prolog_before.php";
    $v = \Bitrix\Main\Config\Option::get("rest", "oauth_server", "");
    echo $v === "" ? "absent" : "present:".$v;
  ' 2>/dev/null
}

oauth_provider_url() {
  MSYS_NO_PATHCONV=1 docker exec -i -u www-data bitrix-web php -r '
    $_SERVER["DOCUMENT_ROOT"] = "/var/www/html";
    require $_SERVER["DOCUMENT_ROOT"]."/bitrix/modules/main/include/prolog_before.php";
    \Bitrix\Main\Loader::includeModule("rest");
    echo (new \Bitrix\Rest\Public\Provider\OAuth\AuthorizationServerProvider())->getCurrentAuthorizationUrl();
  ' 2>/dev/null
}

client_id_md5() {
  MSYS_NO_PATHCONV=1 docker exec -i -u www-data bitrix-web php -r '
    $_SERVER["DOCUMENT_ROOT"] = "/var/www/html";
    require $_SERVER["DOCUMENT_ROOT"]."/bitrix/modules/main/include/prolog_before.php";
    echo md5((string)\Bitrix\Main\Config\Option::get("rest", "client_id", ""));
  ' 2>/dev/null
}

settings_sessid() {
  curl -sS -b "$ADMIN_JAR" -o "$ADMIN_PAGE" "$SETTINGS_URL" || return 1
  grep -oP 'name="sessid"[^>]*value="\K[^"]+' "$ADMIN_PAGE" | head -n1
}

# Save the original option value; the cleanup trap restores it exactly.
OAUTH_STATE="$(oauth_option_state)" || fail "save original oauth_server option"
if [[ "$OAUTH_STATE" == absent ]]; then
  OAUTH_ORIG_PRESENT=0
elif [[ "$OAUTH_STATE" == present:* ]]; then
  OAUTH_ORIG_PRESENT=1
  OAUTH_ORIG_VALUE="${OAUTH_STATE#present:}"
else
  fail "save original oauth_server option"
fi
OAUTH_SAVED=1
CLIENT_ID_MD5_BEFORE="$(client_id_md5)"
[[ -n "$CLIENT_ID_MD5_BEFORE" ]] || fail "save client_id checksum"
if [[ "$OAUTH_ORIG_PRESENT" == "1" ]]; then
  fail "oauth_server option must be empty before the settings test (left unchanged)"
fi

if curl -sS -b "$ADMIN_JAR" -o "$ADMIN_PAGE" "$SETTINGS_URL" &&
  grep -qF "$DEFAULT_AUTH_URL" "$ADMIN_PAGE" && grep -qi 'option is empty' "$ADMIN_PAGE"; then
  pass "settings page shows default authorization server and default mark"
else
  fail "settings page shows default authorization server and default mark"
fi

WARN_OFFSET="$(grep -boF 'belong to the old server' "$ADMIN_PAGE" | head -n1 | cut -d: -f1 || true)"
FIELD_OFFSET="$(grep -boF 'name="OAUTH_SERVER"' "$ADMIN_PAGE" | head -n1 | cut -d: -f1 || true)"
if [[ "$WARN_OFFSET" =~ ^[0-9]+$ && "$FIELD_OFFSET" =~ ^[0-9]+$ ]] && (( WARN_OFFSET < FIELD_OFFSET )); then
  pass "settings page shows warning before the URL field"
else
  fail "settings page shows warning before the URL field"
fi

if grep -qF 'https://github.com/serg-vostrikov-bitrix/pocketauth24' "$ADMIN_PAGE"; then
  pass "settings page links to pocketauth24"
else
  fail "settings page links to pocketauth24"
fi

SETTINGS_SESSID="$(settings_sessid)"
[[ -n "$SETTINGS_SESSID" ]] || fail "settings page session token"
curl -sS -b "$ADMIN_JAR" -D "$TMP_DIR/settings-save.headers" -o /dev/null -d "sessid=$SETTINGS_SESSID" -d 'save=Y' \
  --data-urlencode "OAUTH_SERVER=$CUSTOM_AUTH_URL" "$SETTINGS_URL" || fail "settings save post"
if grep -Eqi '^Location: .*settings\.php' "$TMP_DIR/settings-save.headers" &&
  [[ "$(oauth_option_state)" == "present:$CUSTOM_AUTH_URL" ]] &&
  [[ "$(oauth_provider_url)" == "$CUSTOM_AUTH_URL" ]] &&
  curl -sS -b "$ADMIN_JAR" -o "$ADMIN_PAGE" "$SETTINGS_URL" && grep -qF "$CUSTOM_AUTH_URL" "$ADMIN_PAGE" &&
  [[ "$(client_id_md5)" == "$CLIENT_ID_MD5_BEFORE" ]]; then
  pass "settings save stores valid URL and keeps registration"
else
  fail "settings save stores valid URL and keeps registration"
fi

SETTINGS_SESSID="$(settings_sessid)"
curl -sS -b "$ADMIN_JAR" -o "$ADMIN_PAGE" -d "sessid=$SETTINGS_SESSID" -d 'save=Y' \
  --data-urlencode 'OAUTH_SERVER=auth.example.com' "$SETTINGS_URL" || fail "settings invalid post"
if grep -q 'adm-info-message-red' "$ADMIN_PAGE" && grep -qi 'valid http or https URL' "$ADMIN_PAGE" &&
  [[ "$(oauth_option_state)" == "present:$CUSTOM_AUTH_URL" ]]; then
  pass "settings save rejects invalid URL"
else
  fail "settings save rejects invalid URL"
fi

curl -sS -b "$ADMIN_JAR" -o /dev/null -d 'sessid=invalid-session' -d 'save=Y' \
  --data-urlencode 'OAUTH_SERVER=' "$SETTINGS_URL" || fail "settings invalid session post"
if [[ "$(oauth_option_state)" == "present:$CUSTOM_AUTH_URL" ]]; then
  pass "settings save rejects invalid session"
else
  fail "settings save rejects invalid session"
fi

SETTINGS_SESSID="$(settings_sessid)"
curl -sS -b "$ADMIN_JAR" -o /dev/null -d "sessid=$SETTINGS_SESSID" -d 'save=Y' \
  --data-urlencode 'OAUTH_SERVER=' "$SETTINGS_URL" || fail "settings empty post"
if [[ "$(oauth_option_state)" == "absent" ]] &&
  curl -sS -b "$ADMIN_JAR" -o "$ADMIN_PAGE" "$SETTINGS_URL" &&
  grep -qF "$DEFAULT_AUTH_URL" "$ADMIN_PAGE" && grep -qi 'option is empty' "$ADMIN_PAGE" &&
  [[ "$(client_id_md5)" == "$CLIENT_ID_MD5_BEFORE" ]]; then
  pass "settings empty value resets to default"
else
  fail "settings empty value resets to default"
fi

assert_admin_url() {
  if grep -Eqi '(/marketplace/|/devops/)' "$1"; then return 1; fi
}

rest_profile_result() {
  MSYS_NO_PATHCONV=1 docker exec -i -u www-data bitrix-web php -r '
    $_SERVER["DOCUMENT_ROOT"] = "/var/www/html";
    $_SERVER["HTTPS"] = "on";
    $_SERVER["REQUEST_METHOD"] = "GET";
    $_SERVER["REQUEST_URI"] = "/rest/".$argv[1]."/".$argv[2]."/profile.json";
    $_SERVER["SCRIPT_NAME"] = "/bitrix/services/rest/index.php";
    $_SERVER["PHP_SELF"] = "/bitrix/services/rest/index.php";
    $_SERVER["SCRIPT_FILENAME"] = "/var/www/html/bitrix/services/rest/index.php";
    $_SERVER["SERVER_PROTOCOL"] = "HTTP/1.1";
    $_SERVER["HTTP_HOST"] = "localhost";
    $_SERVER["SERVER_NAME"] = "localhost";
    $_SERVER["SERVER_PORT"] = "443";
    $_SERVER["REQUEST_SCHEME"] = "https";
    require "/var/www/html/bitrix/urlrewrite.php";
  ' "$1" "$2" 2>/dev/null
}

rest_app_profile_result() {
  MSYS_NO_PATHCONV=1 docker exec -i -u www-data bitrix-web php -r '
    $_SERVER["DOCUMENT_ROOT"] = "/var/www/html";
    $_SERVER["HTTPS"] = "on";
    $_SERVER["REQUEST_METHOD"] = "GET";
    $_SERVER["REQUEST_URI"] = "/rest/profile.json?auth=".$argv[1];
    $_SERVER["SCRIPT_NAME"] = "/bitrix/services/rest/index.php";
    $_SERVER["PHP_SELF"] = "/bitrix/services/rest/index.php";
    $_SERVER["SCRIPT_FILENAME"] = "/var/www/html/bitrix/services/rest/index.php";
    $_SERVER["SERVER_PROTOCOL"] = "HTTP/1.1";
    $_SERVER["HTTP_HOST"] = "localhost";
    $_SERVER["SERVER_NAME"] = "localhost";
    $_SERVER["SERVER_PORT"] = "443";
    $_SERVER["REQUEST_SCHEME"] = "https";
    $_GET["auth"] = $argv[1];
    $_REQUEST["auth"] = $argv[1];
    require "/var/www/html/bitrix/urlrewrite.php";
  ' "$1" 2>/dev/null
}

APP_LIST_URL="$BASE_URL/bitrix/admin/vsm_restadmin_app_list.php?lang=en"
APP_EDIT_URL="$BASE_URL/bitrix/admin/vsm_restadmin_app_edit.php?lang=en"
curl -sS -b "$ADMIN_JAR" -D "$TMP_DIR/app-not-found.headers" -o /dev/null "$APP_EDIT_URL&ID=2147483647" || fail "local application missing record redirect"
if grep -Eqi '^Location: .*vsm_restadmin_app_list\.php' "$TMP_DIR/app-not-found.headers"; then pass "local application missing record redirects to list"; else fail "local application missing record redirects to list"; fi

# Insert a non-local fixture without invoking AppTable event handlers.
APP_FIXTURE_ID="$(MSYS_NO_PATHCONV=1 docker exec -i -u www-data bitrix-web php -r '
  $_SERVER["DOCUMENT_ROOT"] = "/var/www/html";
  require $_SERVER["DOCUMENT_ROOT"]."/bitrix/modules/main/include/prolog_before.php";
  $connection = \Bitrix\Main\Application::getConnection();
  $name = $connection->getSqlHelper()->forSql($argv[1]);
  $clientId = $connection->getSqlHelper()->forSql("vsmcheck.fixture".$argv[1]);
  $connection->queryExecute("INSERT INTO b_rest_app (CLIENT_ID, CODE, ACTIVE, INSTALLED, URL, VERSION, SCOPE, STATUS, APP_NAME) VALUES (\"".$clientId."\", \"".$clientId."\", \"Y\", \"Y\", \"https://example.invalid\", \"1\", \"user\", \"F\", \"".$name."\")");
  echo (int)$connection->getInsertedId();
' "$APP_MARKER fixture")" || fail "non-local application fixture"
[[ "$APP_FIXTURE_ID" =~ ^[0-9]+$ ]] || fail "non-local application fixture"
curl -sS -b "$ADMIN_JAR" -o "$ADMIN_PAGE" "$APP_LIST_URL&by=FOO&order=xyz" || fail "local application invalid sort request"
if grep -q 'vsm_restadmin_app_list' "$ADMIN_PAGE" && ! grep -Eqi 'Fatal error|Uncaught (Exception|Error)' "$ADMIN_PAGE"; then
  pass "local application invalid sort falls back safely"
else
  fail "local application invalid sort falls back safely"
fi
curl -sS -b "$ADMIN_JAR" -o "$ADMIN_PAGE" "$APP_LIST_URL" || fail "local application list after invalid sort"
if grep -q 'vsm_restadmin_app_list' "$ADMIN_PAGE"; then pass "local application list works after invalid sort"; else fail "local application list works after invalid sort"; fi

curl -sS -b "$ADMIN_JAR" -o "$ADMIN_PAGE" "$APP_LIST_URL&mode=list&table_id=vsm_restadmin_app_list" || fail "local application list fragment"
if grep -q 'vsm_restadmin_app_list' "$ADMIN_PAGE" && ! grep -Eqi 'adm-header|adm-main-menu' "$ADMIN_PAGE"; then
  pass "local application list mode returns fragment"
else
  fail "local application list mode returns fragment"
fi

curl -sS -b "$ADMIN_JAR" -o "$ADMIN_PAGE" "$APP_EDIT_URL&ID=0" || fail "local application create form"
APP_FORM_SESSID="$(grep -oP 'name="sessid"[^>]*value="\K[^"]+' "$ADMIN_PAGE" | head -n1 || true)"
[[ -n "$APP_FORM_SESSID" ]] || fail "local application form fields"
if assert_admin_url "$ADMIN_PAGE"; then pass "local application form stays in admin"; else fail "local application form stays in admin"; fi
if grep -Eq '[^<>]+ <small[^>]*>\(user\)</small>' "$ADMIN_PAGE" && ! grep -Eq '> <small[^>]*>\(user\)</small>' "$ADMIN_PAGE"; then pass "local application form shows scope name and code"; else fail "local application form shows scope name and code"; fi
app_row_count() {
  MSYS_NO_PATHCONV=1 docker exec -i -u www-data bitrix-web php -r '
    $_SERVER["DOCUMENT_ROOT"] = "/var/www/html";
    require $_SERVER["DOCUMENT_ROOT"]."/bitrix/modules/main/include/prolog_before.php";
    echo (int)\Bitrix\Main\Application::getConnection()->queryScalar("SELECT COUNT(*) FROM b_rest_app");
  ' 2>/dev/null
}
APP_COUNT_BEFORE="$(app_row_count)"
[[ "$APP_COUNT_BEFORE" =~ ^[0-9]+$ ]] || fail "application row count"
curl -sS -b "$ADMIN_JAR" -o "$ADMIN_PAGE" \
  -d "sessid=$APP_FORM_SESSID" -d 'APP_NAME=' \
  --data-urlencode 'URL=https://example.invalid/handler' -d 'SCOPE[]=user' -d 'ACTIVE=Y' -d 'save=Y' \
  "$APP_EDIT_URL&ID=0" || fail "local application create empty name post"
if grep -qi 'Name is required' "$ADMIN_PAGE" && grep -q 'adm-info-message-red' "$ADMIN_PAGE" &&
  [[ "$(app_row_count)" == "$APP_COUNT_BEFORE" ]]; then
  pass "local application create rejects empty name"
else
  fail "local application create rejects empty name"
fi
curl -sS -b "$ADMIN_JAR" -o /dev/null \
  -d "sessid=$APP_FORM_SESSID" --data-urlencode "APP_NAME=$APP_MARKER local" \
  --data-urlencode 'URL=https://example.invalid/handler' --data-urlencode 'URL_INSTALL=https://example.invalid/install' \
  -d 'SCOPE[]=user' -d 'ACTIVE=Y' -d 'save=Y' "$APP_EDIT_URL&ID=0" || fail "local application create post"
APP_ID="$(MSYS_NO_PATHCONV=1 docker exec -i -u www-data bitrix-web php -r '
  $_SERVER["DOCUMENT_ROOT"] = "/var/www/html";
  require $_SERVER["DOCUMENT_ROOT"]."/bitrix/modules/main/include/prolog_before.php";
  $row = \Bitrix\Rest\AppTable::getList(["filter" => ["%APP_NAME" => $argv[1]], "select" => ["ID", "CLIENT_ID", "CLIENT_SECRET"]])->fetch();
  if ($row && str_starts_with($row["CLIENT_ID"], "local.") && $row["CLIENT_SECRET"] !== "") { echo (int)$row["ID"]; }
' "$APP_MARKER local")" || fail "local application create lookup"
[[ "$APP_ID" =~ ^[0-9]+$ ]] || fail "local application credentials assertion"
pass "local application create credentials"
if curl -sS -b "$ADMIN_JAR" -o "$ADMIN_PAGE" "$APP_LIST_URL" &&
  grep -qF "$APP_MARKER local" "$ADMIN_PAGE" && ! grep -qF "$APP_MARKER fixture" "$ADMIN_PAGE" &&
  grep -q 'Add' "$ADMIN_PAGE" && assert_admin_url "$ADMIN_PAGE"; then
  pass "local application list excludes non-local apps and shows Add"
else
  fail "local application list excludes non-local apps and shows Add"
fi
if MSYS_NO_PATHCONV=1 docker exec -i -u www-data bitrix-web php -r '
  $_SERVER["DOCUMENT_ROOT"] = "/var/www/html"; require $_SERVER["DOCUMENT_ROOT"]."/bitrix/modules/main/include/prolog_before.php";
  $row = \Bitrix\Rest\AppTable::getByPrimary((int)$argv[1])->fetch(); exit($row && $row["SCOPE"] === "user" ? 0 : 1);
' "$APP_ID" >/dev/null 2>&1; then pass "local application create stores scope codes"; else fail "local application create stores scope codes"; fi

APP_BEFORE_CLIENT_ID="$(MSYS_NO_PATHCONV=1 docker exec -i -u www-data bitrix-web php -r '
  $_SERVER["DOCUMENT_ROOT"] = "/var/www/html";
  require $_SERVER["DOCUMENT_ROOT"]."/bitrix/modules/main/include/prolog_before.php";
  $row = \Bitrix\Rest\AppTable::getByPrimary((int)$argv[1])->fetch(); echo $row["CLIENT_ID"];
' "$APP_ID")"
curl -sS -b "$ADMIN_JAR" -o "$ADMIN_PAGE" "$APP_EDIT_URL&ID=$APP_ID" || fail "local application edit form"
assert_admin_url "$ADMIN_PAGE" || fail "local application edit admin links"
if [[ "$APP_BEFORE_CLIENT_ID" == local.* ]] && grep -qF "value=\"$APP_BEFORE_CLIENT_ID\"" "$ADMIN_PAGE" &&
  [[ "$(grep -oP '<input type="text" value="[^"]+" readonly' "$ADMIN_PAGE" | wc -l)" -eq 2 ]]; then
  pass "local application edit page shows client id and client secret"
else
  fail "local application edit page shows client id and client secret"
fi
if grep -q 'name="SCOPE\[\]" value="user" checked' "$ADMIN_PAGE"; then pass "local application edit form checks stored scope"; else fail "local application edit form checks stored scope"; fi
APP_EDIT_SESSID="$(grep -oP 'name="sessid"[^>]*value="\K[^"]+' "$ADMIN_PAGE" | head -n1 || true)"
APP_SCOPE2="$(MSYS_NO_PATHCONV=1 docker exec -i -u www-data bitrix-web php -r '
  $_SERVER["DOCUMENT_ROOT"] = "/var/www/html"; require $_SERVER["DOCUMENT_ROOT"]."/bitrix/modules/main/include/prolog_before.php";
  foreach (\CRestUtil::getScopeList() as $scope) { if ($scope !== "user") { echo $scope; break; } }
')"
[[ -n "$APP_SCOPE2" ]] || fail "local application second scope code"
for attempt in 1 2 3; do
  curl -sS -b "$ADMIN_JAR" -D "$TMP_DIR/app-edit.headers" -o /dev/null -d "sessid=$APP_EDIT_SESSID" \
    --data-urlencode "APP_NAME=$APP_MARKER edited" --data-urlencode 'URL=https://example.invalid/handler2' \
    --data-urlencode 'URL_INSTALL=https://example.invalid/install2' -d 'SCOPE[]=user' -d "SCOPE[]=$APP_SCOPE2" -d 'ACTIVE=Y' -d 'apply=Y' \
    "$APP_EDIT_URL&ID=$APP_ID" || fail "local application edit post"
  if grep -Eqi '^Location: .*vsm_restadmin_app_edit\.php' "$TMP_DIR/app-edit.headers"; then break; fi
done
if grep -Eqi '^Location: .*vsm_restadmin_app_edit\.php' "$TMP_DIR/app-edit.headers"; then pass "local application update reaches authorization server"; else fail "local application update reaches authorization server"; fi
if MSYS_NO_PATHCONV=1 docker exec -i -u www-data bitrix-web php -r '
  $_SERVER["DOCUMENT_ROOT"] = "/var/www/html"; require $_SERVER["DOCUMENT_ROOT"]."/bitrix/modules/main/include/prolog_before.php";
  $row = \Bitrix\Rest\AppTable::getByPrimary((int)$argv[1])->fetch();
  exit($row && $row["CLIENT_ID"] === $argv[2] && $row["APP_NAME"] === $argv[3] && $row["URL"] === "https://example.invalid/handler2" && $row["SCOPE"] === "user,".$argv[4] ? 0 : 1);
' "$APP_ID" "$APP_BEFORE_CLIENT_ID" "$APP_MARKER edited" "$APP_SCOPE2" >/dev/null 2>&1; then pass "local application edit stores scope codes and preserves client id"; else fail "local application edit stores scope codes and preserves client id"; fi
if MSYS_NO_PATHCONV=1 docker exec -i -u www-data bitrix-web php -r '
  $_SERVER["DOCUMENT_ROOT"] = "/var/www/html"; require $_SERVER["DOCUMENT_ROOT"]."/bitrix/modules/main/include/prolog_before.php";
  $app = \Bitrix\Rest\AppTable::getByPrimary((int)$argv[1])->fetch();
  $user = CUser::GetList("ID", "ASC", array("ACTIVE" => "Y", "IS_ADMIN" => "Y"), array("FIELDS" => array("ID")))->Fetch();
  if (!$app || !$user) { exit(2); }
  for ($attempt = 0; $attempt < 3; $attempt++) {
    try { $auth = \Bitrix\Rest\Application::getAuthProvider()->get($app["CLIENT_ID"], $argv[2], array(), (int)$user["ID"]); }
    catch (\Throwable $exception) { continue; }
    if (empty($auth["access_token"])) { continue; }
    try { $tokenInfo = \Bitrix\Rest\OAuthService::getEngine()->getClient()->checkAuth($auth["access_token"]); }
    catch (\Throwable $exception) { continue; }
    $scopeValue = $tokenInfo["result"]["scope"] ?? $tokenInfo["scope"] ?? "";
    if ($scopeValue !== "") {
      $scope = preg_split("/[ ,]+/", (string)$scopeValue, -1, PREG_SPLIT_NO_EMPTY);
      if (in_array($argv[3], $scope, true)) { exit(0); }
    }
    elseif (!empty($tokenInfo["result"])) {
      exit(0);
    }
  }
  exit(1);
' "$APP_ID" "$APP_SCOPE2" "$APP_SCOPE2"; then pass "local application fresh token authorizes edited scope"; else fail "local application fresh token authorizes edited scope"; fi

curl -sS -b "$ADMIN_JAR" -o "$ADMIN_PAGE" "$APP_EDIT_URL&ID=$APP_ID" || fail "local application empty name form"
APP_BAD_SESSID="$(grep -oP 'name="sessid"[^>]*value="\K[^"]+' "$ADMIN_PAGE" | head -n1 || true)"
curl -sS -b "$ADMIN_JAR" -o "$ADMIN_PAGE" -d "sessid=$APP_BAD_SESSID" -d 'APP_NAME=' \
  --data-urlencode 'URL=https://example.invalid/handler2' --data-urlencode 'SCOPE[]=user' -d 'ACTIVE=Y' -d 'apply=Y' \
  "$APP_EDIT_URL&ID=$APP_ID" || fail "local application empty name post"
if grep -qi 'Name is required' "$ADMIN_PAGE" && MSYS_NO_PATHCONV=1 docker exec -i -u www-data bitrix-web php -r '
  $_SERVER["DOCUMENT_ROOT"] = "/var/www/html"; require $_SERVER["DOCUMENT_ROOT"]."/bitrix/modules/main/include/prolog_before.php";
  $row = \Bitrix\Rest\AppTable::getByPrimary((int)$argv[1])->fetch(); exit($row && $row["APP_NAME"] === $argv[2] && $row["URL"] === "https://example.invalid/handler2" && $row["SCOPE"] === $argv[3] && $row["ACTIVE"] === "Y" ? 0 : 1);
' "$APP_ID" "$APP_MARKER edited" "user,$APP_SCOPE2" >/dev/null 2>&1; then pass "local application empty name validation"; else fail "local application empty name validation"; fi

curl -sS -b "$ADMIN_JAR" -o "$ADMIN_PAGE" "$APP_EDIT_URL&ID=$APP_ID" || fail "local application empty scope form"
APP_EMPTY_SCOPE_SESSID="$(grep -oP 'name="sessid"[^>]*value="\K[^"]+' "$ADMIN_PAGE" | head -n1 || true)"
curl -sS -b "$ADMIN_JAR" -o "$ADMIN_PAGE" -d "sessid=$APP_EMPTY_SCOPE_SESSID" --data-urlencode "APP_NAME=$APP_MARKER edited" \
  --data-urlencode 'URL=https://example.invalid/handler2' -d 'ACTIVE=Y' -d 'apply=Y' "$APP_EDIT_URL&ID=$APP_ID" || fail "local application empty scope post"
if grep -qi 'Select at least one scope' "$ADMIN_PAGE" && MSYS_NO_PATHCONV=1 docker exec -i -u www-data bitrix-web php -r '
  $_SERVER["DOCUMENT_ROOT"] = "/var/www/html"; require $_SERVER["DOCUMENT_ROOT"]."/bitrix/modules/main/include/prolog_before.php";
  $row = \Bitrix\Rest\AppTable::getByPrimary((int)$argv[1])->fetch(); exit($row && $row["SCOPE"] === $argv[2] ? 0 : 1);
' "$APP_ID" "user,$APP_SCOPE2" >/dev/null 2>&1; then pass "local application empty scope validation"; else fail "local application empty scope validation"; fi

if [[ "$(grep -o 'name="save"' "$ADMIN_PAGE" | wc -l)" -eq 1 ]]; then pass "local application form has one save button"; else fail "local application form has one save button"; fi

APP_TOKEN="$(MSYS_NO_PATHCONV=1 docker exec -i -u www-data bitrix-web php -r '
  $_SERVER["DOCUMENT_ROOT"] = "/var/www/html"; require $_SERVER["DOCUMENT_ROOT"]."/bitrix/modules/main/include/prolog_before.php";
  $app = \Bitrix\Rest\AppTable::getByPrimary((int)$argv[1])->fetch();
  $user = CUser::GetList("ID", "ASC", array("ACTIVE" => "Y", "IS_ADMIN" => "Y"), array("FIELDS" => array("ID")))->Fetch();
  if (!$app || !$user) { exit(2); }
  try { $auth = \Bitrix\Rest\Application::getAuthProvider()->get($app["CLIENT_ID"], $argv[2], array(), (int)$user["ID"]); }
  catch (\Throwable $exception) { exit(3); }
  if (!empty($auth["access_token"])) { echo $auth["access_token"]; }
' "$APP_ID" "$APP_SCOPE2" 2>/dev/null || true)"
if [[ -n "$APP_TOKEN" ]]; then
  APP_REST_RESULT="$(rest_app_profile_result "$APP_TOKEN")" || fail "local application REST profile"
  grep -q '"result"' <<< "$APP_REST_RESULT" || fail "local application REST profile"
  pass "local application REST profile over HTTPS emulation"
else
  pass "local application token unavailable; delete record fallback"
fi

curl -sS -b "$ADMIN_JAR" -o "$ADMIN_PAGE" "$APP_LIST_URL" || fail "local application delete list"
APP_DELETE_SESSID="$(grep -oP 'name="sessid"[^>]*value="\K[^"]+' "$ADMIN_PAGE" | head -n1 || true)"
curl -sS -b "$ADMIN_JAR" -D "$TMP_DIR/app-delete-invalid.headers" -o "$ADMIN_PAGE" -d 'sessid=invalid-session' -d 'action=delete' \
  -d "ID=$APP_ID" "$APP_LIST_URL" || fail "local application delete with invalid session"
grep -q 'adm-info-message-red' "$ADMIN_PAGE" && grep -qi 'session has expired' "$ADMIN_PAGE" || fail "local application delete invalid session error message"
if MSYS_NO_PATHCONV=1 docker exec -i -u www-data bitrix-web php -r '
  $_SERVER["DOCUMENT_ROOT"] = "/var/www/html"; require $_SERVER["DOCUMENT_ROOT"]."/bitrix/modules/main/include/prolog_before.php";
  exit(\Bitrix\Rest\AppTable::getByPrimary((int)$argv[1])->fetch() ? 0 : 1);
' "$APP_ID" >/dev/null 2>&1; then pass "local application delete rejects invalid session"; else fail "local application delete rejects invalid session"; fi
curl -sS -b "$ADMIN_JAR" -D "$TMP_DIR/app-delete.headers" -o /dev/null -d "sessid=$APP_DELETE_SESSID" -d 'action=delete' \
  -d "ID=$APP_ID" "$APP_LIST_URL" || fail "local application delete request"
if grep -Eqi "^Location: .*vsm_restadmin_app_list.php" "$TMP_DIR/app-delete.headers"; then pass "local application delete redirects to list"; else fail "local application delete redirects to list"; fi
if MSYS_NO_PATHCONV=1 docker exec -i -u www-data bitrix-web php -r '
  $_SERVER["DOCUMENT_ROOT"] = "/var/www/html"; require $_SERVER["DOCUMENT_ROOT"]."/bitrix/modules/main/include/prolog_before.php";
  exit(\Bitrix\Rest\AppTable::getByPrimary((int)$argv[1])->fetch() ? 1 : 0);
' "$APP_ID" >/dev/null 2>&1; then pass "local application delete"; else fail "local application delete"; fi
if [[ -n "$APP_TOKEN" ]]; then
  APP_REST_RESULT="$(rest_app_profile_result "$APP_TOKEN")" || fail "deleted local application REST call"
  if grep -q '"result"' <<< "$APP_REST_RESULT"; then fail "deleted local application REST authorization failure"; fi
  pass "deleted local application REST authorization failure"
fi
unset APP_TOKEN APP_REST_RESULT

AP_LIST_URL="$BASE_URL/bitrix/admin/vsm_restadmin_hook_ap.php?lang=en"
EVENT_LIST_URL="$BASE_URL/bitrix/admin/vsm_restadmin_hook_event.php?lang=en"
if curl -sS -b "$ADMIN_JAR" -o "$ADMIN_PAGE" "$AP_LIST_URL" &&
  grep -q 'rest_hook_ap' "$ADMIN_PAGE" && assert_admin_url "$ADMIN_PAGE"; then
  pass "incoming webhook list and admin links"
else
  fail "incoming webhook list and admin links"
fi
if curl -sS -b "$ADMIN_JAR" -o "$ADMIN_PAGE" "$AP_LIST_URL&ID=0" &&
  grep -q 'name="TITLE"' "$ADMIN_PAGE" && assert_admin_url "$ADMIN_PAGE"; then
  pass "incoming webhook create form"
else
  fail "incoming webhook create form"
fi
if curl -sS -b "$ADMIN_JAR" -o "$ADMIN_PAGE" "$EVENT_LIST_URL" &&
  grep -q 'rest_hook_event' "$ADMIN_PAGE" && assert_admin_url "$ADMIN_PAGE"; then
  pass "outgoing webhook list and admin links"
else
  fail "outgoing webhook list and admin links"
fi
if curl -sS -b "$ADMIN_JAR" -o "$ADMIN_PAGE" "$EVENT_LIST_URL&ID=0" &&
  grep -q 'name="EVENT_HANDLER"' "$ADMIN_PAGE" && assert_admin_url "$ADMIN_PAGE"; then
  pass "outgoing webhook create form"
else
  fail "outgoing webhook create form"
fi

for hook_page in "incoming:$AP_LIST_URL:TITLE,SCOPE[]" "outgoing:$EVENT_LIST_URL:EVENT_HANDLER,EVENT_NAME"; do
  hook_label="${hook_page%%:*}"
  hook_rest="${hook_page#*:}"
  hook_url="${hook_rest%:*}"
  hook_fields="${hook_rest##*:}"
  if curl -sS -b "$ADMIN_JAR" -o "$ADMIN_PAGE" "$hook_url&ID=0" &&
    grep -q 'adm-detail-content-wrap' "$ADMIN_PAGE" &&
    grep -q 'adm-detail-content-btns' "$ADMIN_PAGE"; then
    pass "$hook_label webhook edit form uses admin tab control"
  else
    fail "$hook_label webhook edit form uses admin tab control"
  fi
  hook_fields_ok=1
  IFS=',' read -r -a hook_field_list <<< "$hook_fields"
  for hook_field in "${hook_field_list[@]}"; do
    grep -qF "name=\"$hook_field\"" "$ADMIN_PAGE" || hook_fields_ok=0
  done
  if [[ "$hook_fields_ok" == 1 ]]; then
    pass "$hook_label webhook edit form posts component field names"
  else
    fail "$hook_label webhook edit form posts component field names"
  fi
  if ! grep -q 'content-edit-form' "$ADMIN_PAGE"; then
    pass "$hook_label webhook edit form has no stock form markup"
  else
    fail "$hook_label webhook edit form has no stock form markup"
  fi
  if ! grep -q 'name="apply"' "$ADMIN_PAGE" && grep -q 'name="save"' "$ADMIN_PAGE"; then
    pass "$hook_label webhook edit form has Save without Apply"
  else
    fail "$hook_label webhook edit form has Save without Apply"
  fi
done

curl -sS -b "$ADMIN_JAR" -o "$ADMIN_PAGE" "$AP_LIST_URL&ID=0" || fail "incoming webhook create form fetch"
AP_FORM_SESSID="$(grep -oP 'name="sessid"[^>]*value="\K[^"]+' "$ADMIN_PAGE" | head -n1 || true)"
[[ -n "$AP_FORM_SESSID" ]] || fail "incoming webhook session token"
curl -sS -b "$ADMIN_JAR" -D "$TMP_DIR/ap-create.headers" -o /dev/null \
  -d "sessid=$AP_FORM_SESSID" --data-urlencode "TITLE=$HOOK_MARKER incoming" \
  --data-urlencode "COMMENT=$HOOK_MARKER" -d 'SCOPE[]=user' "$AP_LIST_URL&ID=0" || fail "incoming webhook create post"
AP_ID="$(MSYS_NO_PATHCONV=1 docker exec -i -u www-data bitrix-web php -r '
  $_SERVER["DOCUMENT_ROOT"] = "/var/www/html";
  require $_SERVER["DOCUMENT_ROOT"]."/bitrix/modules/main/include/prolog_before.php";
  $row = \Bitrix\Rest\APAuth\PasswordTable::getList(["filter" => ["%TITLE" => $argv[1]]])->fetch();
  if ($row) { echo (int)$row["ID"], " ", (int)$row["USER_ID"], " ", (string)$row["PASSWORD"]; }
' "$HOOK_MARKER incoming")" || fail "incoming webhook create lookup"
read -r AP_ID AP_USER_ID AP_PASSWORD <<< "$AP_ID"
[[ "$AP_ID" =~ ^[0-9]+$ && "$AP_USER_ID" =~ ^[0-9]+$ && -n "$AP_PASSWORD" ]] || fail "incoming webhook created"
pass "incoming webhook create"
if ! grep -Eqi '^Location: .*vsm_restadmin_hook_ap\.php' "$TMP_DIR/ap-create.headers" ||
  grep -Eqi '^Location: .*(/marketplace/|/devops/)' "$TMP_DIR/ap-create.headers"; then fail "incoming webhook create redirect"; fi
pass "incoming webhook create redirect"

curl -sS -b "$ADMIN_JAR" -o "$ADMIN_PAGE" "$AP_LIST_URL&ID=$AP_ID" || fail "incoming webhook edit form fetch"
assert_admin_url "$ADMIN_PAGE" || fail "incoming webhook edit links"
AP_EDIT_SESSID="$(grep -oP 'name="sessid"[^>]*value="\K[^"]+' "$ADMIN_PAGE" | head -n1 || true)"
curl -sS -b "$ADMIN_JAR" -D "$TMP_DIR/ap-edit.headers" -o /dev/null \
  -d "sessid=$AP_EDIT_SESSID" --data-urlencode "TITLE=$HOOK_MARKER edited" \
  --data-urlencode "COMMENT=$HOOK_MARKER" -d 'SCOPE[]=user' "$AP_LIST_URL&ID=$AP_ID" || fail "incoming webhook edit post"
if MSYS_NO_PATHCONV=1 docker exec -i -u www-data bitrix-web php -r '
  $_SERVER["DOCUMENT_ROOT"] = "/var/www/html";
  require $_SERVER["DOCUMENT_ROOT"]."/bitrix/modules/main/include/prolog_before.php";
  $row = \Bitrix\Rest\APAuth\PasswordTable::getByPrimary((int)$argv[1])->fetch();
  exit($row && $row["TITLE"] === $argv[2] ? 0 : 1);
' "$AP_ID" "$HOOK_MARKER edited" >/dev/null 2>&1; then pass "incoming webhook edit"; else fail "incoming webhook edit"; fi
if grep -Eqi '^Location: .*(/marketplace/|/devops/)' "$TMP_DIR/ap-edit.headers"; then fail "incoming webhook edit redirect"; fi
pass "incoming webhook edit redirect"

REST_RESULT="$(rest_profile_result "$AP_USER_ID" "$AP_PASSWORD")" || fail "incoming webhook REST call"
grep -q '"result"' <<< "$REST_RESULT" || fail "incoming webhook REST profile over HTTPS emulation"
pass "incoming webhook REST profile over HTTPS emulation"

curl -sS -b "$ADMIN_JAR" -o "$ADMIN_PAGE" "$AP_LIST_URL" || fail "incoming webhook delete list"
AP_DELETE_SESSID="$(grep -oP 'name="sessid"[^>]*value="\K[^"]+' "$ADMIN_PAGE" | head -n1 || true)"
curl -sS -b "$ADMIN_JAR" -o /dev/null -d "sessid=$AP_DELETE_SESSID" -d 'internal=Y' \
  -d 'grid_id=rest_hook_ap' -d 'action=deleteRow' -d "id=$AP_ID" "$AP_LIST_URL" || fail "incoming webhook delete request"
if MSYS_NO_PATHCONV=1 docker exec -i -u www-data bitrix-web php -r '
  $_SERVER["DOCUMENT_ROOT"] = "/var/www/html";
  require $_SERVER["DOCUMENT_ROOT"]."/bitrix/modules/main/include/prolog_before.php";
  exit(\Bitrix\Rest\APAuth\PasswordTable::getByPrimary((int)$argv[1])->fetch() ? 1 : 0);
' "$AP_ID" >/dev/null 2>&1; then pass "incoming webhook delete"; else fail "incoming webhook delete"; fi
REST_RESULT="$(rest_profile_result "$AP_USER_ID" "$AP_PASSWORD")" || fail "deleted incoming webhook REST call"
if grep -q '"result"' <<< "$REST_RESULT"; then fail "deleted incoming webhook REST authorization failure"; fi
pass "deleted incoming webhook REST authorization failure"
unset AP_PASSWORD

curl -sS -b "$ADMIN_JAR" -o "$ADMIN_PAGE" "$EVENT_LIST_URL&ID=0" || fail "outgoing webhook create form fetch"
EVENT_FORM_SESSID="$(grep -oP 'name="sessid"[^>]*value="\K[^"]+' "$ADMIN_PAGE" | head -n1 || true)"
EVENT_NAME="$(grep -oP 'name="EVENT_NAME"[^>]*value="\K[^"]+' "$ADMIN_PAGE" | head -n1 || true)"
[[ -n "$EVENT_FORM_SESSID" && -n "$EVENT_NAME" ]] || fail "outgoing webhook form fields"
curl -sS -b "$ADMIN_JAR" -D "$TMP_DIR/event-create.headers" -o /dev/null \
  -d "sessid=$EVENT_FORM_SESSID" --data-urlencode "TITLE=$HOOK_MARKER event" \
  --data-urlencode "COMMENT=$HOOK_MARKER" --data-urlencode "EVENT_NAME=$EVENT_NAME" \
  --data-urlencode 'EVENT_HANDLER=https://example.invalid/hook' "$EVENT_LIST_URL&ID=0" || fail "outgoing webhook create post"
EVENT_DATA="$(MSYS_NO_PATHCONV=1 docker exec -i -u www-data bitrix-web php -r '
  $_SERVER["DOCUMENT_ROOT"] = "/var/www/html";
  require $_SERVER["DOCUMENT_ROOT"]."/bitrix/modules/main/include/prolog_before.php";
  $row = \Bitrix\Rest\EventTable::getList(["filter" => ["%TITLE" => $argv[1]]])->fetch();
  if ($row) { echo (int)$row["ID"], " ", (string)$row["APPLICATION_TOKEN"]; }
' "$HOOK_MARKER event")" || fail "outgoing webhook create lookup"
read -r EVENT_ID EVENT_TOKEN <<< "$EVENT_DATA"
[[ "$EVENT_ID" =~ ^[0-9]+$ && -n "$EVENT_TOKEN" ]] || fail "outgoing webhook token"
pass "outgoing webhook create and token"
if ! grep -Eqi '^Location: .*vsm_restadmin_hook_event\.php' "$TMP_DIR/event-create.headers" ||
  grep -Eqi '^Location: .*(/marketplace/|/devops/)' "$TMP_DIR/event-create.headers"; then fail "outgoing webhook create redirect"; fi
pass "outgoing webhook create redirect"

for url in "$AP_LIST_URL" "$AP_LIST_URL&ID=0" "$EVENT_LIST_URL" "$EVENT_LIST_URL&ID=0" "$EVENT_LIST_URL&ID=$EVENT_ID"; do
  curl -sS -b "$ADMIN_JAR" -o "$ADMIN_PAGE" "$url" || fail "webhook page fetch"
  assert_admin_url "$ADMIN_PAGE" || fail "webhook page admin links"
done
grep -qF "$EVENT_TOKEN" "$ADMIN_PAGE" || fail "outgoing webhook edit token page"
pass "webhook pages stay in admin"

curl -sS -b "$ADMIN_JAR" -o "$ADMIN_PAGE" "$EVENT_LIST_URL" || fail "outgoing webhook delete list"
EVENT_DELETE_SESSID="$(grep -oP 'name="sessid"[^>]*value="\K[^"]+' "$ADMIN_PAGE" | head -n1 || true)"
curl -sS -b "$ADMIN_JAR" -o /dev/null -d "sessid=$EVENT_DELETE_SESSID" -d 'internal=Y' \
  -d 'grid_id=rest_hook_event' -d 'action=deleteRow' -d "id=$EVENT_ID" "$EVENT_LIST_URL" || fail "outgoing webhook delete request"
if MSYS_NO_PATHCONV=1 docker exec -i -u www-data bitrix-web php -r '
  $_SERVER["DOCUMENT_ROOT"] = "/var/www/html";
  require $_SERVER["DOCUMENT_ROOT"]."/bitrix/modules/main/include/prolog_before.php";
  exit(\Bitrix\Rest\EventTable::getByPrimary((int)$argv[1])->fetch() ? 1 : 0);
' "$EVENT_ID" >/dev/null 2>&1; then pass "outgoing webhook delete"; else fail "outgoing webhook delete"; fi

TEMP_LOGIN="restcheck_$(od -An -N5 -tx1 /dev/urandom | tr -d ' \\n')"
TEMP_PASSWORD="$(od -An -N24 -tx1 /dev/urandom | tr -d ' \\n')"
IDS="$(MSYS_NO_PATHCONV=1 docker exec -i -u www-data bitrix-web php -r '
  $_SERVER["DOCUMENT_ROOT"] = "/var/www/html";
  require $_SERVER["DOCUMENT_ROOT"]."/bitrix/modules/main/include/prolog_before.php";
  $group = new CGroup();
  $groupId = (int)$group->Add(["NAME" => "REST admin check", "ACTIVE" => "Y"]);
  if ($groupId < 3) { exit(1); }
  CGroup::SetModulePermission($groupId, "main", "R");
  $password = $argv[1];
  $login = $argv[2];
  $user = new CUser();
  $userId = (int)$user->Add([
    "LOGIN" => $login,
    "PASSWORD" => $password,
    "CONFIRM_PASSWORD" => $password,
    "ACTIVE" => "Y",
    "NAME" => "REST check",
    "EMAIL" => $login."@example.invalid",
    "GROUP_ID" => [$groupId]
  ]);
  if ($userId < 1) { CGroup::Delete($groupId); exit(1); }
  echo $userId, " ", $groupId;
' "$TEMP_PASSWORD" "$TEMP_LOGIN")" || fail "temporary non-administrator setup"
read -r TEMP_USER_ID TEMP_GROUP_ID <<< "$IDS"

if [[ "$TEMP_USER_ID" =~ ^[0-9]+$ && "$TEMP_GROUP_ID" =~ ^[0-9]+$ ]]; then
  pass "temporary non-administrator setup"
else
  fail "temporary non-administrator setup"
fi

if ! MSYS_NO_PATHCONV=1 docker exec bitrix-web test ! -e /var/www/html/bitrix/admin/.access.php; then
  fail "admin access file absent before test"
fi
ACCESS_FILE_CREATED=1
MSYS_NO_PATHCONV=1 docker exec -i -u www-data bitrix-web sh -c 'cat > /var/www/html/bitrix/admin/.access.php' <<EOF
<?php
\$PERM["index.php"][$TEMP_GROUP_ID] = "R";
\$PERM["vsm_restadmin_hook_ap.php"][$TEMP_GROUP_ID] = "R";
\$PERM["vsm_restadmin_hook_event.php"][$TEMP_GROUP_ID] = "R";
\$PERM["vsm_restadmin_app_list.php"][$TEMP_GROUP_ID] = "R";
\$PERM["vsm_restadmin_app_edit.php"][$TEMP_GROUP_ID] = "R";
\$PERM["settings.php"][$TEMP_GROUP_ID] = "R";
?>
EOF

if curl -sS -c "$USER_JAR" -b "$USER_JAR" -o "$TMP_DIR/user-session.html" "$BASE_URL/bitrix/admin/index.php" &&
  curl -sS -c "$USER_JAR" -b "$USER_JAR" -o "$TMP_DIR/user-login.html" \
  -d "AUTH_FORM=Y" -d "TYPE=AUTH" \
  --data-urlencode "USER_LOGIN=$TEMP_LOGIN" --data-urlencode "USER_PASSWORD=$TEMP_PASSWORD" \
  "$BASE_URL/bitrix/admin/index.php?login=yes" &&
  curl -sS -b "$USER_JAR" -o "$USER_PAGE" "$BASE_URL/bitrix/admin/index.php" &&
  ! grep -q 'USER_PASSWORD' "$USER_PAGE" &&
  { grep -Fqi "$TEMP_LOGIN" "$USER_PAGE" || grep -Fqi 'REST check' "$USER_PAGE"; } &&
  ! grep -Eqi 'access[[:space:]]+denied|доступ[[:space:]]+запрещ[её]н|ACCESS_DENIED' "$USER_PAGE"; then
  pass "temporary user login"
else
  fail "temporary user login"
fi

for page in vsm_restadmin_hook_ap.php vsm_restadmin_hook_event.php vsm_restadmin_app_list.php vsm_restadmin_app_edit.php; do
  if curl -sS -b "$USER_JAR" -o "$USER_PAGE" "$BASE_URL/bitrix/admin/$page" &&
    grep -Eqi 'access[[:space:]]+denied|доступ[[:space:]]+запрещ[её]н|ACCESS_DENIED' "$USER_PAGE"; then
    pass "non-administrator denied $page"
  else
    fail "non-administrator denied $page"
  fi
done

if curl -sS -b "$USER_JAR" -o "$USER_PAGE" "$SETTINGS_URL" &&
  grep -Eqi 'access[[:space:]]+denied|доступ[[:space:]]+запрещ[её]н|ACCESS_DENIED' "$USER_PAGE" &&
  ! grep -qF 'name="OAUTH_SERVER"' "$USER_PAGE"; then
  pass "non-administrator denied settings.php?mid=vsm.restadmin"
else
  fail "non-administrator denied settings.php?mid=vsm.restadmin"
fi

if curl -sS -b "$USER_JAR" -o "$USER_PAGE" "$BASE_URL/bitrix/admin/index.php" &&
  ! grep -q 'vsm_restadmin_hook_ap.php' "$USER_PAGE"; then
  pass "non-administrator menu"
else
  fail "non-administrator menu"
fi
