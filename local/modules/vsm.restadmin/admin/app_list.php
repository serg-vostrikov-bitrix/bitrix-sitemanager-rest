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
	$APPLICATION->SetTitle(GetMessage('VSM_RESTADMIN_APP_LIST_TITLE'));
	require $_SERVER['DOCUMENT_ROOT'].'/bitrix/modules/main/include/prolog_admin_after.php';
	echo (new CAdminMessage(['MESSAGE' => GetMessage('VSM_RESTADMIN_NO_REST'), 'TYPE' => 'ERROR']))->Show();
	require $_SERVER['DOCUMENT_ROOT'].'/bitrix/modules/main/include/epilog_admin.php';
	return;
}
$listUrl = '/bitrix/admin/vsm_restadmin_app_list.php?lang='.urlencode(LANGUAGE_ID);
$deleteError = '';
if ($_SERVER['REQUEST_METHOD'] === 'POST' && ($_POST['action'] ?? '') === 'delete')
{
	if (!check_bitrix_sessid())
	{
		$deleteError = GetMessage('VSM_RESTADMIN_APP_SESSION_ERROR');
	}
	else
	{
		$id = (int)($_POST['ID'] ?? 0);
		$app = $id > 0 ? \Bitrix\Rest\AppTable::getByPrimary($id)->fetch() : null;
		if ($app && $app['STATUS'] === \Bitrix\Rest\AppTable::STATUS_LOCAL)
		{
			$result = \Bitrix\Rest\AppTable::delete($id);
			if ($result->isSuccess())
			{
				LocalRedirect($listUrl);
			}
			$deleteError = implode(' ', $result->getErrorMessages());
		}
		else
		{
			$deleteError = GetMessage('VSM_RESTADMIN_APP_DELETE_ERROR');
		}
	}
}

$tableId = 'vsm_restadmin_app_list';
$sorting = new CAdminSorting($tableId, 'ID', 'DESC');
$adminList = new CAdminList($tableId, $sorting);
$adminList->AddHeaders([
	['id' => 'ID', 'content' => 'ID', 'sort' => 'ID', 'default' => true],
	['id' => 'APP_NAME', 'content' => GetMessage('VSM_RESTADMIN_APP_NAME'), 'sort' => 'APP_NAME', 'default' => true],
	['id' => 'CLIENT_ID', 'content' => GetMessage('VSM_RESTADMIN_APP_CLIENT_ID'), 'sort' => 'CLIENT_ID', 'default' => true],
	['id' => 'URL', 'content' => GetMessage('VSM_RESTADMIN_APP_URL'), 'sort' => 'URL', 'default' => true],
	['id' => 'ACTIVE', 'content' => GetMessage('VSM_RESTADMIN_APP_ACTIVE'), 'sort' => 'ACTIVE', 'default' => true],
	['id' => 'DATE_FINISH', 'content' => GetMessage('VSM_RESTADMIN_APP_DATE_FINISH'), 'sort' => 'DATE_FINISH', 'default' => false],
]);
$deleteIds = [];
$allowedOrderFields = ['ID', 'APP_NAME', 'CLIENT_ID', 'URL', 'ACTIVE', 'DATE_FINISH'];
$orderBy = strtoupper((string)$sorting->GetField());
$orderDirection = strtoupper((string)$sorting->GetOrder());
if (!in_array($orderBy, $allowedOrderFields, true))
{
	$orderBy = 'ID';
}
if (!in_array($orderDirection, ['ASC', 'DESC'], true))
{
	$orderDirection = 'DESC';
}
$rows = \Bitrix\Rest\AppTable::getList([
	'filter' => ['=STATUS' => \Bitrix\Rest\AppTable::STATUS_LOCAL],
	'order' => [$orderBy => $orderDirection],
	'select' => ['ID', 'APP_NAME', 'CLIENT_ID', 'URL', 'ACTIVE', 'DATE_FINISH'],
]);
while ($app = $rows->fetch())
{
	$deleteIds[] = (int)$app['ID'];
	// AddRow stores raw values: CAdminListRow escapes them on output.
	$row = $adminList->AddRow($app['ID'], [
		'ID' => (int)$app['ID'],
		'APP_NAME' => (string)$app['APP_NAME'],
		'CLIENT_ID' => (string)$app['CLIENT_ID'],
		'URL' => (string)$app['URL'],
		'ACTIVE' => (string)$app['ACTIVE'],
		'DATE_FINISH' => $app['DATE_FINISH'] ? (string)$app['DATE_FINISH'] : '',
	]);
	$row->AddViewField('APP_NAME', '<a href="/bitrix/admin/vsm_restadmin_app_edit.php?lang='.urlencode(LANGUAGE_ID).'&ID='.(int)$app['ID'].'">'.htmlspecialcharsbx($app['APP_NAME']).'</a>');
	$row->AddActions([
		['ICON' => 'edit', 'TEXT' => GetMessage('VSM_RESTADMIN_EDIT'), 'ACTION' => "window.location.href='/bitrix/admin/vsm_restadmin_app_edit.php?lang=".CUtil::JSEscape(LANGUAGE_ID).'&ID='.(int)$app['ID']."';"],
		['ICON' => 'delete', 'TEXT' => GetMessage('VSM_RESTADMIN_DELETE'), 'ACTION' => "if(confirm('".CUtil::JSEscape(GetMessage('VSM_RESTADMIN_APP_DELETE_CONFIRM'))."')){var f=document.getElementById('vsm-restadmin-delete-".(int)$app['ID']."');f.submit();}"],
	]);
}
$adminList->CheckListMode();
$APPLICATION->SetTitle(GetMessage('VSM_RESTADMIN_APP_LIST_TITLE'));
require $_SERVER['DOCUMENT_ROOT'].'/bitrix/modules/main/include/prolog_admin_after.php';
if ($deleteError !== '')
{
	echo (new CAdminMessage(['MESSAGE' => htmlspecialcharsbx($deleteError), 'TYPE' => 'ERROR']))->Show();
}
$contextMenu = new CAdminContextMenu([[
	'TEXT' => GetMessage('VSM_RESTADMIN_ADD'),
	'LINK' => '/bitrix/admin/vsm_restadmin_app_edit.php?lang='.urlencode(LANGUAGE_ID).'&ID=0',
	'TITLE' => GetMessage('VSM_RESTADMIN_ADD'),
	'ICON' => 'btn_new',
]]);
$contextMenu->Show();
foreach ($deleteIds as $deleteId)
{
	?><form id="vsm-restadmin-delete-<?=$deleteId?>" method="post" action="<?=htmlspecialcharsbx($listUrl)?>" style="display:none"><?=bitrix_sessid_post()?><input type="hidden" name="action" value="delete"><input type="hidden" name="ID" value="<?=$deleteId?>"></form><?php
}
$adminList->DisplayList();
require $_SERVER['DOCUMENT_ROOT'].'/bitrix/modules/main/include/epilog_admin.php';
