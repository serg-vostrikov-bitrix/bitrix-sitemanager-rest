<?php
if (!defined('B_PROLOG_INCLUDED') || B_PROLOG_INCLUDED !== true)
{
	die();
}

/**
 * Admin-style template for the stock bitrix:rest.hook.event.edit component.
 * The component saves the data. This template only renders the form.
 *
 * @var array $arParams
 * @var array $arResult
 * @var CBitrixComponentTemplate $this
 */

use Bitrix\Main\Localization\Loc;

$c = \Bitrix\Main\Text\Converter::getHtmlConverter();

// The stock template ships the component messages; reuse them so the texts stay identical.
Loc::loadMessages($_SERVER['DOCUMENT_ROOT'].'/bitrix/components/bitrix/rest.hook.event.edit/templates/.default/template.php');
Loc::loadMessages($_SERVER['DOCUMENT_ROOT'].BX_ROOT.'/modules/rest/scope.php');

if (!empty($arResult['ERROR']))
{
	echo (new CAdminMessage(['MESSAGE' => $arResult['ERROR'], 'TYPE' => 'ERROR', 'HTML' => true]))->Show();
}
if (empty($arResult['ERROR']) && isset($_GET['success']))
{
	echo (new CAdminMessage(['MESSAGE' => Loc::getMessage('REST_HEVE_SUCCESS'), 'TYPE' => 'OK']))->Show();
}

$info = $arResult['INFO'];
$tabControl = new CAdminTabControl('vsmRestHookEventTabs', [
	['DIV' => 'vsm_hook_event', 'TAB' => Loc::getMessage('REST_HEVE_EVENT_HANDLER'), 'TITLE' => Loc::getMessage('REST_HEVE_EVENT_HANDLER')],
]);
?>
<style>
	.vsm-event-wrap { display: flex; gap: 40px; align-items: flex-start; }
	.vsm-event-list { flex: 1 1 auto; columns: 2 280px; column-gap: 24px; }
	.vsm-event-group { break-inside: avoid; margin-bottom: 12px; }
	.vsm-event-group label { display: block; padding: 2px 0; }
	.vsm-event-group small { color: #888; }
	.vsm-event-hint { flex: 0 0 300px; }
	.vsm-hook-hint { color: #888; font-weight: normal; }
</style>
<form method="post" action="<?=POST_FORM_ACTION_URI?>" enctype="multipart/form-data" name="bx_event_edit_form">
<?=bitrix_sessid_post()?>
<?php
$tabControl->Begin();
$tabControl->BeginNextTab();

if ($info['ID'] > 0):
?>
	<tr>
		<td width="40%" class="adm-detail-valign-top">
			<?=Loc::getMessage('REST_HEVE_APPLICATION_TOKEN')?>:<br>
			<span class="vsm-hook-hint"><?=Loc::getMessage('REST_HEVE_APPLICATION_TOKEN_DESC')?></span>
		</td>
		<td width="60%">
			<input type="text" readonly="readonly" size="50" value="<?=$c->encode($info['APPLICATION_TOKEN'])?>"><br>
			<input type="hidden" name="APPLICATION_TOKEN_REGEN" value="N">
			<input type="checkbox" name="APPLICATION_TOKEN_REGEN" id="APPLICATION_TOKEN_REGEN" value="Y"> <label for="APPLICATION_TOKEN_REGEN"><?=Loc::getMessage('REST_HEVE_APPLICATION_TOKEN_REGEN')?></label>
		</td>
	</tr>
<?php
endif;
?>
	<tr class="adm-detail-required-field">
		<td width="40%"><label for="vsm_event_handler"><?=Loc::getMessage('REST_HEVE_EVENT_HANDLER')?>:</label></td>
		<td width="60%"><input type="text" id="vsm_event_handler" name="EVENT_HANDLER" size="50" value="<?=$c->encode($info['EVENT_HANDLER'])?>"></td>
	</tr>
	<tr>
		<td><label for="vsm_event_title"><?=Loc::getMessage('REST_HEVE_TITLE')?>:</label></td>
		<td><input type="text" id="vsm_event_title" name="TITLE" size="50" value="<?=$c->encode($info['TITLE'])?>"></td>
	</tr>
	<tr>
		<td class="adm-detail-valign-top"><label for="vsm_event_comment"><?=Loc::getMessage('REST_HEVE_COMMENT')?>:</label></td>
		<td><textarea id="vsm_event_comment" name="COMMENT" cols="50" rows="4"><?=$c->encode($info['COMMENT'] ?? '')?></textarea></td>
	</tr>
<?php
if (is_array($arResult['EVENTS'])):
	$hintHtml = '';
	$listHtml = '';
	foreach ($arResult['EVENTS'] as $scope => $eventList)
	{
		$scopeHtml = '';
		foreach ($eventList as $event)
		{
			$event = mb_strtoupper($event);
			if (!array_key_exists($event, $arResult['EVENTS_DESC']))
			{
				continue;
			}
			$desc = $arResult['EVENTS_DESC'][$event];
			$eventTitle = $desc['name'] <> '' ? $desc['name'] : $desc['code'];
			$selected = $event === $info['EVENT_NAME'];
			$eventCode = $c->encode($event);

			$hintHtml .= '<div id="hint_'.$eventCode.'" style="display:'.($selected ? 'block' : 'none').'"><b>'.$eventTitle.'</b><p>'.$desc['descr'].'</p></div>';
			$scopeHtml .= '<label for="'.$eventCode.'"><input type="radio" name="EVENT_NAME" id="'.$eventCode.'" value="'.$eventCode.'"'
				.($selected ? ' checked="checked"' : '').' onclick="showEventHint(this.value)"> '
				.$c->encode($eventTitle).' <small>('.$eventCode.')</small></label>';
		}
		if ($scopeHtml !== '')
		{
			$scopeName = mb_strtoupper($scope) === 'LOG'
				? Loc::getMessage('REST_SCOPE_LOG_MSGVER_1')
				: Loc::getMessage('REST_SCOPE_'.mb_strtoupper($scope));
			$listHtml .= '<div class="vsm-event-group"><b>'.$c->encode($scopeName).'</b><div style="padding-left:20px">'.$scopeHtml.'</div></div>';
		}
	}
?>
	<tr class="heading"><td colspan="2"><?=Loc::getMessage('REST_HEVE_EVENT_NAME')?> <span class="required">*</span></td></tr>
	<tr>
		<td colspan="2">
			<div class="vsm-event-wrap">
				<div class="vsm-event-list"><?=$listHtml?></div>
				<div class="vsm-event-hint" id="event_hint"><?=$hintHtml?></div>
			</div>
			<script>
				var selectedHint = '<?=CUtil::JSEscape($info['EVENT_NAME'])?>';
				function showEventHint(e)
				{
					if (selectedHint && BX('hint_' + selectedHint))
					{
						BX.hide(BX('hint_' + selectedHint));
					}
					BX.show(BX('hint_' + e));
					selectedHint = e;
				}
			</script>
		</td>
	</tr>
<?php
endif;

$tabControl->Buttons(['btnApply' => false, 'back_url' => $arParams['LIST_URL'], 'ajaxMode' => false]);
$tabControl->End();
?>
</form>
