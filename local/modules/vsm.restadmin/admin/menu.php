<?php

IncludeModuleLangFile(__FILE__);

global $USER;
if (!$USER || !$USER->IsAdmin())
{
	return array();
}

return array(
	array(
		'parent_menu' => 'global_menu_services',
		'section' => 'vsm_restadmin',
		'sort' => 500,
		'text' => GetMessage('VSM_RESTADMIN_MENU_SECTION'),
		'title' => GetMessage('VSM_RESTADMIN_MENU_SECTION'),
		'icon' => 'util_menu_icon',
		'page_icon' => 'util_page_icon',
		'items_id' => 'menu_vsm_restadmin',
		'items' => array(
			array(
				'text' => GetMessage('VSM_RESTADMIN_MENU_INCOMING'),
				'url' => 'vsm_restadmin_hook_ap.php?lang='.LANG,
			),
			array(
				'text' => GetMessage('VSM_RESTADMIN_MENU_OUTGOING'),
				'url' => 'vsm_restadmin_hook_event.php?lang='.LANG,
			),
			array(
				'text' => GetMessage('VSM_RESTADMIN_MENU_APPS'),
				'url' => 'vsm_restadmin_app_list.php?lang='.LANG,
				'more_url' => array('vsm_restadmin_app_edit.php'),
			),
		),
	),
);
