<?php
/**
 * Module settings page: authorization server URL of the stock REST module.
 * Bitrix opens it at /bitrix/admin/settings.php?mid=vsm.restadmin.
 */
use Bitrix\Main\Config\Option;

global $APPLICATION, $USER;
if (!$USER->IsAdmin())
{
	$APPLICATION->AuthForm(GetMessage('ACCESS_DENIED'));
	return;
}

IncludeModuleLangFile(__FILE__);
if (!\Bitrix\Main\Loader::includeModule('rest'))
{
	echo (new CAdminMessage(['MESSAGE' => GetMessage('VSM_RESTADMIN_OPT_NO_REST'), 'TYPE' => 'ERROR']))->Show();
	return;
}

$languageId = LANGUAGE_ID;
$settingsUrl = '/bitrix/admin/settings.php?mid=vsm.restadmin&lang='.urlencode($languageId);
$savedUrl = (string)Option::get('rest', 'oauth_server', '');
$formValue = $savedUrl;
$errors = array();

if ($_SERVER['REQUEST_METHOD'] === 'POST' && !empty($_POST['save']))
{
	$formValue = trim((string)($_POST['OAUTH_SERVER'] ?? ''));
	if (!check_bitrix_sessid())
	{
		$errors[] = GetMessage('VSM_RESTADMIN_OPT_SESSION_ERROR');
	}
	elseif ($formValue === '')
	{
		Option::delete('rest', array('name' => 'oauth_server'));
		LocalRedirect($settingsUrl);
	}
	elseif (!filter_var($formValue, FILTER_VALIDATE_URL) || !in_array(strtolower((string)parse_url($formValue, PHP_URL_SCHEME)), array('http', 'https'), true))
	{
		$errors[] = GetMessage('VSM_RESTADMIN_OPT_URL_INVALID');
	}
	else
	{
		Option::set('rest', 'oauth_server', $formValue);
		LocalRedirect($settingsUrl);
	}
}

$currentUrl = (new \Bitrix\Rest\Public\Provider\OAuth\AuthorizationServerProvider())->getCurrentAuthorizationUrl();
$tabControl = new CAdminTabControl('vsmRestAdminOptionTabs', array(array('DIV' => 'edit1', 'TAB' => GetMessage('VSM_RESTADMIN_OPT_TAB'), 'TITLE' => GetMessage('VSM_RESTADMIN_OPT_TITLE'))));
foreach ($errors as $error)
{
	?><div class="adm-info-message-red"><?=htmlspecialcharsbx($error)?></div><?php
}
?>
<form method="post" action="<?=htmlspecialcharsbx($settingsUrl)?>">
<?=bitrix_sessid_post()?>
<?php $tabControl->Begin(); $tabControl->BeginNextTab(); ?>
<tr><td colspan="2"><div class="adm-info-message"><?=GetMessage('VSM_RESTADMIN_OPT_WARNING')?></div></td></tr>
<tr><td width="40%"><label for="OAUTH_SERVER"><?=GetMessage('VSM_RESTADMIN_OPT_URL')?></label></td><td width="60%"><input type="text" id="OAUTH_SERVER" name="OAUTH_SERVER" value="<?=htmlspecialcharsbx($formValue)?>" size="50" maxlength="1000"></td></tr>
<tr><td><?=GetMessage('VSM_RESTADMIN_OPT_CURRENT')?></td><td><b><?=htmlspecialcharsbx($currentUrl)?></b><?php if ($savedUrl === ''): ?> <i><?=GetMessage('VSM_RESTADMIN_OPT_DEFAULT')?></i><?php endif; ?></td></tr>
<tr><td colspan="2"><?=GetMessage('VSM_RESTADMIN_OPT_OWN_SERVER')?> <a href="https://github.com/serg-vostrikov-bitrix/pocketauth24" target="_blank" rel="noopener">pocketauth24</a></td></tr>
<?php $tabControl->Buttons(); ?>
<input type="submit" name="save" value="<?=htmlspecialcharsbx(GetMessage('VSM_RESTADMIN_OPT_SAVE'))?>" class="adm-btn-save">
<?php $tabControl->End(); ?>
</form>
