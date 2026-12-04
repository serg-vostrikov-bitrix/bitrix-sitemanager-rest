<?php

if (class_exists('vsm_restadmin'))
{
	return;
}

IncludeModuleLangFile(__FILE__);

class vsm_restadmin extends CModule
{
	public $MODULE_ID = 'vsm.restadmin';
	public $MODULE_VERSION;
	public $MODULE_VERSION_DATE;
	public $MODULE_NAME;
	public $MODULE_DESCRIPTION;
	public $PARTNER_NAME = 'VSM';
	public $PARTNER_URI = 'https://github.com/serg-vostrikov-bitrix';

	public function __construct()
	{
		$version = array();
		include __DIR__.'/version.php';

		$this->MODULE_VERSION = $arModuleVersion['VERSION'];
		$this->MODULE_VERSION_DATE = $arModuleVersion['VERSION_DATE'];
		$this->MODULE_NAME = GetMessage('VSM_RESTADMIN_MODULE_NAME');
		$this->MODULE_DESCRIPTION = GetMessage('VSM_RESTADMIN_MODULE_DESCRIPTION');
	}

	public function DoInstall()
	{
		global $APPLICATION;

		if (!IsModuleInstalled('rest'))
		{
			$message = GetMessage('VSM_RESTADMIN_REST_REQUIRED');
			$APPLICATION->ThrowException($message);
			return false;
		}

		if (!$this->InstallFiles())
		{
			return false;
		}
		RegisterModule($this->MODULE_ID);
		return true;
	}

	public function DoUninstall()
	{
		$this->UnInstallFiles();
		UnRegisterModule($this->MODULE_ID);
		return true;
	}

	public function InstallFiles()
	{
		$source = __DIR__.'/admin';
		$target = $_SERVER['DOCUMENT_ROOT'].'/bitrix/admin';
		if (!CopyDirFiles($source, $target, true, true, false))
		{
			return false;
		}
		// Component templates for the webhook edit forms.
		foreach ($this->getComponentTemplateNames() as $name)
		{
			$from = __DIR__.'/components/bitrix/'.$name.'/vsm_admin';
			$to = $_SERVER['DOCUMENT_ROOT'].'/local/templates/.default/components/bitrix/'.$name.'/vsm_admin';
			if (!CopyDirFiles($from, $to, true, true, false))
			{
				return false;
			}
		}
		return true;
	}

	protected function getComponentTemplateNames()
	{
		return array('rest.hook.ap.edit', 'rest.hook.event.edit');
	}

	public function UnInstallFiles()
	{
		$target = $_SERVER['DOCUMENT_ROOT'].'/bitrix/admin';
		$pages = array(
			'vsm_restadmin_hook_ap.php',
			'vsm_restadmin_hook_event.php',
			'vsm_restadmin_app_list.php',
			'vsm_restadmin_app_edit.php',
		);
		foreach ($pages as $page)
		{
			DeleteDirFilesEx('/bitrix/admin/'.$page);
		}
		// Delete only our own template folders, never the parent component folders.
		foreach ($this->getComponentTemplateNames() as $name)
		{
			DeleteDirFilesEx('/local/templates/.default/components/bitrix/'.$name.'/vsm_admin');
		}
		return true;
	}
}
