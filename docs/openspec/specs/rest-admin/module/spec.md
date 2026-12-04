# rest-admin/module Specification

## Purpose

Lets an administrator install and remove the REST admin section as one Bitrix
module, and limits the section to administrators.

## Requirements

### Requirement: Module installs from the module list
The module `vsm.restadmin` SHALL appear in the admin module list
(`/bitrix/admin/partner_modules.php`). The administrator SHALL install it with
the standard "Install" action. The installer SHALL stop with an error if the
`rest` module is not installed.

#### Scenario: Install on a site with the rest module
- **WHEN** the administrator installs `vsm.restadmin` and the `rest` module is installed
- **THEN** the module list shows `vsm.restadmin` as installed

#### Scenario: Install without the rest module
- **WHEN** the administrator installs `vsm.restadmin` and the `rest` module is not installed
- **THEN** the installer shows an error that names the `rest` module
- **AND** the module stays not installed

### Requirement: Module uninstalls without data loss
The administrator SHALL uninstall the module with the standard "Uninstall"
action. Uninstall SHALL remove the admin pages and the menu entry. Uninstall
SHALL NOT delete local applications or webhooks.

#### Scenario: Uninstall keeps REST data
- **WHEN** the administrator uninstalls `vsm.restadmin` and local applications and webhooks exist
- **THEN** the "REST" menu section disappears
- **AND** the local applications and webhooks still exist and still answer REST calls

### Requirement: Admin menu section
When the module is installed, the admin menu SHALL show a "REST" section with
three items: "Incoming webhooks", "Outgoing webhooks" and "Local applications".

#### Scenario: Menu after install
- **WHEN** an administrator opens any admin page after install
- **THEN** the admin menu shows the "REST" section with the three items

### Requirement: Only administrators open the pages
Every page of the module SHALL open only for a user in the administrators
group. For any other user, the page SHALL show the standard Bitrix
"access denied" page, and the menu SHALL NOT show the "REST" section.

#### Scenario: Non-administrator opens a page by URL
- **WHEN** an authorized user who is not an administrator opens a module page by its URL
- **THEN** the page shows the standard "access denied" page
- **AND** the page does not show or change any REST data
