<?php
require $_SERVER['DOCUMENT_ROOT'].'/bitrix/modules/main/include/prolog_admin_before.php';

global $APPLICATION, $USER;
if (!$USER->IsAdmin())
{
	$APPLICATION->AuthForm(GetMessage('ACCESS_DENIED'));
	return;
}

IncludeModuleLangFile(__FILE__);
if (!\Bitrix\Main\Loader::includeModule('rest'))
{
	$APPLICATION->SetTitle(GetMessage('VSM_RESTADMIN_APP_EDIT_TITLE'));
	require $_SERVER['DOCUMENT_ROOT'].'/bitrix/modules/main/include/prolog_admin_after.php';
	echo (new CAdminMessage(['MESSAGE' => GetMessage('VSM_RESTADMIN_NO_REST'), 'TYPE' => 'ERROR']))->Show();
	require $_SERVER['DOCUMENT_ROOT'].'/bitrix/modules/main/include/epilog_admin.php';
	return;
}
$languageId = LANGUAGE_ID;
$listUrl = '/bitrix/admin/vsm_restadmin_app_list.php?lang='.urlencode($languageId);
$id = max(0, (int)($_REQUEST['ID'] ?? 0));
$errors = array();
$app = $id > 0 ? \Bitrix\Rest\AppTable::getByPrimary($id)->fetch() : null;
if ($id > 0 && (!$app || $app['STATUS'] !== \Bitrix\Rest\AppTable::STATUS_LOCAL))
{
	LocalRedirect($listUrl);
}
$isPost = $_SERVER['REQUEST_METHOD'] === 'POST';
// Known scope codes first, then stored codes that the site no longer reports, so a save keeps them.
$storedScopes = array_values(array_filter(explode(',', (string)($app['SCOPE'] ?? ''))));
$scopes = array_values(array_unique(array_merge(array_map('strval', \CRestUtil::getScopeList()), $storedScopes)));
// Human names come from the rest module messages, as in the stock webhook form. The code is the fallback.
\Bitrix\Main\Localization\Loc::loadMessages($_SERVER['DOCUMENT_ROOT'].BX_ROOT.'/modules/rest/scope.php');
$scopeNames = array();
foreach ($scopes as $scope)
{
	$scopeKey = strtoupper($scope) === 'LOG' ? 'REST_SCOPE_LOG_MSGVER_1' : 'REST_SCOPE_'.strtoupper($scope);
	$scopeName = (string)\Bitrix\Main\Localization\Loc::getMessage($scopeKey);
	$scopeNames[$scope] = $scopeName !== '' ? $scopeName : $scope;
}
$values = array(
	'APP_NAME' => $app['APP_NAME'] ?? '',
	'URL' => $app['URL'] ?? '',
	'URL_INSTALL' => $app['URL_INSTALL'] ?? '',
	'SCOPE' => array_filter(explode(',', (string)($app['SCOPE'] ?? ''))),
	'ACTIVE' => $app['ACTIVE'] ?? 'Y',
);
if ($isPost)
{
	$values['APP_NAME'] = trim((string)($_POST['APP_NAME'] ?? ''));
	$values['URL'] = trim((string)($_POST['URL'] ?? ''));
	$values['URL_INSTALL'] = trim((string)($_POST['URL_INSTALL'] ?? ''));
	$values['SCOPE'] = array_values(array_intersect(array_map('strval', (array)($_POST['SCOPE'] ?? [])), $scopes));
	$values['ACTIVE'] = isset($_POST['ACTIVE']) && $_POST['ACTIVE'] === 'Y' ? 'Y' : 'N';
	if (!check_bitrix_sessid())
	{
		$errors[] = GetMessage('VSM_RESTADMIN_APP_SESSION_ERROR');
	}
	if ($values['APP_NAME'] === '')
	{
		$errors[] = GetMessage('VSM_RESTADMIN_APP_NAME_REQUIRED');
	}
	if ($values['URL'] === '')
	{
		$errors[] = GetMessage('VSM_RESTADMIN_APP_URL_REQUIRED');
	}
	elseif (!filter_var($values['URL'], FILTER_VALIDATE_URL) || !in_array(strtolower((string)parse_url($values['URL'], PHP_URL_SCHEME)), array('http', 'https'), true))
	{
		$errors[] = GetMessage('VSM_RESTADMIN_APP_URL_INVALID');
	}
	if ($values['URL_INSTALL'] !== '' && (!filter_var($values['URL_INSTALL'], FILTER_VALIDATE_URL) || !in_array(strtolower((string)parse_url($values['URL_INSTALL'], PHP_URL_SCHEME)), array('http', 'https'), true)))
	{
		$errors[] = GetMessage('VSM_RESTADMIN_APP_INSTALL_URL_INVALID');
	}
	if (!$values['SCOPE'])
	{
		$errors[] = GetMessage('VSM_RESTADMIN_APP_SCOPE_REQUIRED');
	}
	if (!$errors)
	{
		$fields = array(
			'APP_NAME' => $values['APP_NAME'],
			'URL' => $values['URL'],
			'URL_INSTALL' => $values['URL_INSTALL'],
			'SCOPE' => implode(',', $values['SCOPE']),
			'ACTIVE' => $values['ACTIVE'],
		);
		if ($id > 0)
		{
			// AppTable::update() saves the row first and then calls the authorization server.
			// A transaction keeps the row unchanged when the server call fails.
			$connection = \Bitrix\Main\Application::getConnection();
			$connection->startTransaction();
			try
			{
				$fields['STATUS'] = \Bitrix\Rest\AppTable::STATUS_LOCAL;
				$result = \Bitrix\Rest\AppTable::update($id, $fields);
				if ($result->isSuccess())
				{
					$connection->commitTransaction();
				}
				else
				{
					$connection->rollbackTransaction();
				}
			}
			catch (\Throwable $exception)
			{
				$connection->rollbackTransaction();
				$result = new \Bitrix\Main\Result();
				$result->addError(new \Bitrix\Main\Error($exception->getMessage()));
			}
		}
		else
		{
			try
			{
				if (!\Bitrix\Rest\OAuthService::getEngine()->isRegistered())
				{
					\Bitrix\Rest\OAuthService::register();
				}
				$fields += array(
					'STATUS' => \Bitrix\Rest\AppTable::STATUS_LOCAL,
					'INSTALLED' => \Bitrix\Rest\AppTable::INSTALLED,
					'USER_INSTALL' => \Bitrix\Rest\AppTable::INACTIVE,
					'MOBILE' => \Bitrix\Rest\AppTable::INACTIVE,
					'VERSION' => '1',
					'ACCESS' => '',
				);
				$result = \Bitrix\Rest\AppTable::add($fields);
				$id = (int)$result->getId();
				if ($result->isSuccess())
				{
					$created = \Bitrix\Rest\AppTable::getByPrimary($id)->fetch();
					if (!$created || str_starts_with((string)$created['CLIENT_ID'], 'no_client_id_'))
					{
						\Bitrix\Rest\AppTable::delete($id);
						$id = 0;
						$result = new \Bitrix\Main\Result();
						$result->addError(new \Bitrix\Main\Error(GetMessage('VSM_RESTADMIN_APP_CREDENTIALS_ERROR')));
					}
				}
			}
			catch (\Throwable $exception)
			{
				$result = new \Bitrix\Main\Result();
				$result->addError(new \Bitrix\Main\Error(GetMessage('VSM_RESTADMIN_APP_CREDENTIALS_ERROR')));
			}
		}
		if ($result->isSuccess())
		{
			$targetUrl = !empty($_POST['apply']) ? '/bitrix/admin/vsm_restadmin_app_edit.php?lang='.urlencode($languageId).'&ID='.$id : $listUrl;
			LocalRedirect($targetUrl);
		}
		foreach ($result->getErrorMessages() as $error)
		{
			$errors[] = $error;
		}
	}
}
if (!$app && $id > 0)
{
	$app = \Bitrix\Rest\AppTable::getByPrimary($id)->fetch();
}
$APPLICATION->SetTitle(GetMessage($id > 0 ? 'VSM_RESTADMIN_APP_EDIT_TITLE' : 'VSM_RESTADMIN_APP_ADD_TITLE'));
require $_SERVER['DOCUMENT_ROOT'].'/bitrix/modules/main/include/prolog_admin_after.php';
if ($errors)
{
	foreach ($errors as $error)
	{
		?><div class="adm-info-message-red"><?=htmlspecialcharsbx($error)?></div><?php
	}
}
$tabControl = new CAdminTabControl('vsmRestAdminAppTabs', array(array('DIV' => 'edit1', 'TAB' => GetMessage('VSM_RESTADMIN_APP_TAB'), 'TITLE' => GetMessage('VSM_RESTADMIN_APP_TAB'))));
?>
<form method="post" action="<?=htmlspecialcharsbx('/bitrix/admin/vsm_restadmin_app_edit.php?lang='.$languageId.'&ID='.$id)?>">
<?=bitrix_sessid_post()?>
<?php $tabControl->Begin(); $tabControl->BeginNextTab(); ?>
<tr><td width="40%"><label for="APP_NAME"> <?=GetMessage('VSM_RESTADMIN_APP_NAME')?> <span class="required">*</span></label></td><td width="60%"><input type="text" id="APP_NAME" name="APP_NAME" value="<?=htmlspecialcharsbx($values['APP_NAME'])?>" size="50" maxlength="1000"></td></tr>
<tr><td><label for="URL"><?=GetMessage('VSM_RESTADMIN_APP_URL')?> <span class="required">*</span></label></td><td><input type="url" id="URL" name="URL" value="<?=htmlspecialcharsbx($values['URL'])?>" size="50" maxlength="1000"></td></tr>
<tr><td><label for="URL_INSTALL"><?=GetMessage('VSM_RESTADMIN_APP_INSTALL_URL')?></label></td><td><input type="url" id="URL_INSTALL" name="URL_INSTALL" value="<?=htmlspecialcharsbx($values['URL_INSTALL'])?>" size="50" maxlength="1000"></td></tr>
<tr><td class="adm-detail-valign-top"><?=GetMessage('VSM_RESTADMIN_APP_SCOPES')?></td><td><div style="columns:3 240px;column-gap:24px"><?php foreach ($scopes as $scope): ?><label style="display:block;padding:2px 0;break-inside:avoid"><input type="checkbox" name="SCOPE[]" value="<?=htmlspecialcharsbx($scope)?>" <?=in_array($scope, $values['SCOPE'], true) ? 'checked' : ''?>> <?=htmlspecialcharsbx($scopeNames[$scope])?> <small style="color:#888">(<?=htmlspecialcharsbx($scope)?>)</small></label><?php endforeach; ?></div></td></tr>
<tr><td><?=GetMessage('VSM_RESTADMIN_APP_ACTIVE')?></td><td><input type="checkbox" name="ACTIVE" value="Y" <?=$values['ACTIVE'] === 'Y' ? 'checked' : ''?>></td></tr>
<?php if ($id > 0 && $app): ?>
<tr><td><?=GetMessage('VSM_RESTADMIN_APP_CLIENT_ID')?></td><td><input type="text" value="<?=htmlspecialcharsbx($app['CLIENT_ID'])?>" readonly size="50"></td></tr>
<tr><td><?=GetMessage('VSM_RESTADMIN_APP_CLIENT_SECRET')?></td><td><input type="text" value="<?=htmlspecialcharsbx($app['CLIENT_SECRET'])?>" readonly size="50"></td></tr>
<?php endif; $tabControl->Buttons(array('back_url' => $listUrl)); $tabControl->End(); ?>
</form>
<?php require $_SERVER['DOCUMENT_ROOT'].'/bitrix/modules/main/include/epilog_admin.php';
