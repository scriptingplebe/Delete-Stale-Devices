# Azure Function – Automated Stale Device Cleanup

## IMPORTANT – PROJECT STATUS

This project is a continuation of a previous PowerShell-based stale-device cleanup project. The primary difference is that the workflow is being transitioned from manual terminal execution into Azure Functions to provide scheduled execution, improved automation, and modular processing.

**This project is currently under development and is not yet complete.**

The intended architecture consists of four Azure Functions that separate device inventory, credential collection, and device cleanup into independent workflows.

The separation is intended to address execution timeout issues encountered when running all operations within a single Azure Function on a Consumption Plan.

## Project Overview

The purpose of this project is to automate the identification, reporting, and removal of stale devices within a Microsoft Entra ID and Microsoft Intune environment.

The automation uses Microsoft Graph API, Azure Functions, Azure Blob Storage, and Azure Storage Queues to process device information and coordinate downstream operations.

The primary objectives are:

- Identify devices that have not signed in within a defined period.
- Retrieve relevant device inventory information.
- Collect BitLocker recovery information.
- Collect Windows LAPS information.
- Export collected information for reporting and auditing.
- Automatically remove stale devices from the tenant.
- Reduce the amount of manual administrative work required for device lifecycle management.

## Architecture

The project is designed around four Azure Functions.

### 1. Device Inventory and Filtering

The first function is responsible for retrieving device information and identifying devices that meet the configured stale-device criteria.

Responsibilities:

- Connect to Microsoft Graph using Managed Identity.
- Retrieve Entra ID device information.
- Evaluate device last sign-in activity.
- Identify devices exceeding the configured stale-device threshold.
- Filter devices based on operating system and other requirements.
- Export filtered device information to Azure Blob Storage.
- Send messages to an Azure Storage Queue to initiate downstream processing.

### 2. BitLocker and LAPS Collection

The separate functions will handle the collection of BitLocker recovery information and Windows LAPS credentials.

Responsibilities:

- Retrieve BitLocker recovery information.
- Retrieve Windows LAPS local administrator credentials.
- Associate collected information with the appropriate devices.
- Export results to designated Blob Storage containers.

This functionality is being separated from the primary inventory function because collecting BitLocker and LAPS information within the same execution resulted in timeout issues on the Consumption Plan.

### 3. Device Cleanup

The fourth function will process devices identified as stale and perform the required cleanup operations.

Responsibilities:

- Retrieve identified devices.
- Validate devices against the cleanup criteria.
- Remove applicable device records from Microsoft Entra ID.
- Remove applicable managed-device records from Microsoft Intune.
- Record successful and unsuccessful cleanup operations.

Deletion operations will be implemented with appropriate validation to prevent unintended device removal.

### 4. Additional Processing / Orchestration

The fourth function will support the remaining processing and orchestration requirements as the project develops.

Its final responsibilities will be determined as the individual workflows are separated and tested.

## Azure Resources

The project requires the following Azure resources:

- Azure Function App.
- Azure Storage Account.
- Azure Blob Storage containers.
- Azure Storage Queue.
- System-assigned or user-assigned Managed Identity.

### Blob Storage Configuration

Before deploying the functions, ensure the required Blob Storage containers have been created.

Storage account and container information should be configured through Function App Application Settings rather than hardcoded into the scripts.

Required application settings:

| Environment Variable | Purpose |
|---|---|
| `InventoryStorageAccountName` | Storage account used for device inventory processing. |
| `InventoryContainerName` | Blob container used for inventory exports. |

Additional environment variables may be introduced as the project develops.

## Microsoft Graph API Permissions

The Function App uses Managed Identity authentication to communicate with Microsoft Graph.

The following Application permissions were assigned to the Managed Identity for the current inventory and credential collection implementation:

| Permission | Purpose |
|---|---|
| `Device.Read.All` | Read Entra ID device information. |
| `BitlockerKey.Read.All` | Retrieve BitLocker recovery information. |
| `DeviceManagementServiceConfig.Read.All` | Read Intune service configuration information. |
| `DeviceLocalCredential.Read.All` | Retrieve Windows LAPS credentials. |

Additional permissions may be required for the device deletion workflow.
Depending on the deletion operations implemented, permissions such as the following may be necessary:

- `Device.ReadWrite.All`
- `DeviceManagementManagedDevices.ReadWrite.All`

All permissions should be assigned according to the specific operations performed by
