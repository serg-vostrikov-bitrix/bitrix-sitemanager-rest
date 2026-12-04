<?php
require $_SERVER['DOCUMENT_ROOT'].'/bitrix/modules/main/include/prolog_admin_before.php';

global $APPLICATION, $USER;
if (!$USER->IsAdmin())
{
	$APPLICATION->AuthForm(GetMessage('ACCESS_DENIED'));
	return;
}

IncludeModuleLangFile(__FILE__);
$languageId = LANGUAGE_ID;
$listUrl = '/bitrix/admin/vsm_restadmin_hook_event.php?lang='.$languageId;
$editUrl = $listUrl.'&ID=#id#';
$isEdit = array_key_exists('ID', $_GET);
$APPLICATION->SetTitle(GetMessage($isEdit ? 'VSM_RESTADMIN_HOOK_EVENT_TITLE' : 'VSM_RESTADMIN_HOOK_EVENT_LIST_TITLE'));
require $_SERVER['DOCUMENT_ROOT'].'/bitrix/modules/main/include/prolog_admin_after.php';

if (!$isEdit)
{
	$contextMenu = new CAdminContextMenu(array(
		array(
			'TEXT' => GetMessage('VSM_RESTADMIN_ADD'),
			'LINK' => $listUrl.'&ID=0',
			'TITLE' => GetMessage('VSM_RESTADMIN_ADD'),
			'ICON' => 'btn_new',
		),
	));
	$contextMenu->Show();
}

\Bitrix\Main\UI\Extension::load('sidepanel');
$APPLICATION->IncludeComponent(
	'bitrix:rest.hook.event.'.($isEdit ? 'edit' : 'list'),
	$isEdit ? 'vsm_admin' : '',
	array(
		'ID' => $isEdit ? (int)$_GET['ID'] : 0,
		'EDIT_URL_TPL' => $editUrl,
		'LIST_URL' => $listUrl,
		'SET_TITLE' => 'Y',
	),
	false
);
require $_SERVER['DOCUMENT_ROOT'].'/bitrix/modules/main/include/epilog_admin.php';
