<?php
if (!defined('B_PROLOG_INCLUDED') || B_PROLOG_INCLUDED !== true)
{
	die();
}

/**
 * Admin-style template for the stock bitrix:rest.hook.ap.edit component.
 * The component saves the data. This template only renders the form.
 *
 * @var array $arParams
 * @var array $arResult
 * @var CBitrixComponentTemplate $this
 */

use Bitrix\Main\Localization\Loc;

$c = \Bitrix\Main\Text\Converter::getHtmlConverter();

// The stock template ships the component messages; reuse them so the texts stay identical.
Loc::loadMessages($_SERVER['DOCUMENT_ROOT'].'/bitrix/components/bitrix/rest.hook.ap.edit/templates/.default/template.php');
Loc::loadMessages($_SERVER['DOCUMENT_ROOT'].BX_ROOT.'/modules/rest/scope.php');

if (!$arResult['HTTPS'])
{
	$httpsCode = defined('REST_APAUTH_ALLOW_HTTP') ? 'REST_HAPE_HTTPS_WARNING' : 'REST_HAPE_HTTPS_ERROR';
	echo (new CAdminMessage(['MESSAGE' => Loc::getMessage($httpsCode), 'TYPE' => 'ERROR', 'HTML' => true]))->Show();
}
if (!empty($arResult['ERROR']))
{
	echo (new CAdminMessage(['MESSAGE' => $arResult['ERROR'], 'TYPE' => 'ERROR', 'HTML' => true]))->Show();
}
if (empty($arResult['ERROR']) && isset($_GET['success']))
{
	echo (new CAdminMessage(['MESSAGE' => Loc::getMessage('REST_HAPE_SUCCESS'), 'TYPE' => 'OK']))->Show();
}

$info = $arResult['INFO'];
$tabControl = new CAdminTabControl('vsmRestHookApTabs', [
	['DIV' => 'vsm_hook_ap', 'TAB' => Loc::getMessage('REST_HAPE_TITLE'), 'TITLE' => Loc::getMessage('REST_HAPE_TITLE')],
]);
?>
<style>
	.vsm-scope-list { columns: 3 260px; column-gap: 24px; }
	.vsm-scope-list label { display: block; padding: 2px 0; break-inside: avoid; }
	.vsm-scope-list small { color: #888; }
	.vsm-hook-password { font-size: 160%; font-weight: bold; padding: 6px 0; word-break: break-all; }
</style>
<form method="post" action="<?=POST_FORM_ACTION_URI?>" enctype="multipart/form-data" name="bx_ap_edit_form">
<?=bitrix_sessid_post()?>
<?php
$tabControl->Begin();
$tabControl->BeginNextTab();

if (!empty($info['PASSWORD'])):
?>
	<tr class="heading"><td colspan="2"><?=Loc::getMessage('REST_HAPE_AP')?></td></tr>
	<tr>
		<td colspan="2" align="center">
			<div><?=Loc::getMessage('REST_HAPE_AP_NOTE')?></div>
			<div class="vsm-hook-password"><?=$c->encode($info['PASSWORD'])?></div>
			<div><?=Loc::getMessage('REST_HAPE_AP_EXAMPLE')?>: <b><?=$c->encode($arResult['EXAMPLE'])?></b></div>
		</td>
	</tr>
<?php
endif;

if ($info['ID'] > 0):
?>
	<tr>
		<td width="40%"><?=Loc::getMessage('REST_HAPE_DATE_CREATE')?>:</td>
		<td width="60%"><?=$c->encode($info['DATE_CREATE'])?></td>
	</tr>
	<tr>
		<td><?=Loc::getMessage('REST_HAPE_DATE_LOGIN')?>:</td>
		<td><?=$info['DATE_LOGIN'] ? $c->encode($info['DATE_LOGIN']) : Loc::getMessage('REST_HAPE_DATE_LOGIN_NEVER')?></td>
	</tr>
<?php
	if ($info['DATE_LOGIN']):
?>
	<tr>
		<td><?=Loc::getMessage('REST_HAPE_LAST_IP')?>:</td>
		<td><?=$c->encode($info['LAST_IP'])?></td>
	</tr>
<?php
	endif;
endif;
?>
	<tr>
		<td width="40%"><label for="vsm_hook_title"><?=Loc::getMessage('REST_HAPE_TITLE')?>:</label></td>
		<td width="60%"><input type="text" id="vsm_hook_title" name="TITLE" size="50" value="<?=$c->encode($info['TITLE'])?>"></td>
	</tr>
	<tr>
		<td class="adm-detail-valign-top"><label for="vsm_hook_comment"><?=Loc::getMessage('REST_HAPE_COMMENT')?>:</label></td>
		<td><textarea id="vsm_hook_comment" name="COMMENT" cols="50" rows="4"><?=$c->encode($info['COMMENT'] ?? '')?></textarea></td>
	</tr>
<?php
if (is_array($arResult['SCOPE'])):
?>
	<tr class="heading"><td colspan="2"><?=Loc::getMessage('REST_HAPE_SCOPE')?></td></tr>
	<tr>
		<td colspan="2">
			<div class="vsm-scope-list">
<?php
	foreach ($arResult['SCOPE'] as $scope)
	{
		$scopeName = mb_strtoupper($scope) === 'LOG'
			? Loc::getMessage('REST_SCOPE_LOG_MSGVER_1')
			: Loc::getMessage('REST_SCOPE_'.mb_strtoupper($scope));
		$scopeName = (string)$scopeName === '' ? $c->encode($scope) : $c->encode($scopeName);
		$scopeCode = $c->encode($scope);
		$checked = in_array($scope, (array)($info['SCOPE'] ?? []), true) ? ' checked="checked"' : '';
?>
				<label for="APP_<?=$scopeCode?>"><input type="checkbox" name="SCOPE[]" id="APP_<?=$scopeCode?>" value="<?=$scopeCode?>"<?=$checked?>> <?=$scopeName?> <small>(<?=$scopeCode?>)</small></label>
<?php
	}
?>
			</div>
		</td>
	</tr>
<?php
endif;

$tabControl->Buttons(['btnApply' => false, 'back_url' => $arParams['LIST_URL'], 'ajaxMode' => false]);
$tabControl->End();
?>
</form>
