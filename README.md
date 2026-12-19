# Azure Function – Automated Stale Device Cleanup

## Project Status

This project is a continuation of a previous PowerShell-based stale-device cleanup solution. The primary objective is to transition the existing workflow from manual terminal execution into Azure Functions, providing scheduled execution, improved automation, and modular processing.

The solution is designed around four independent Azure Functions responsible for device inventory, credential collection, and device lifecycle cleanup.

Separating these operations addresses execution timeout limitations encountered when performing all operations within a single Azure Function, particularly when operating on a Consumption Plan.

## Project Overview

The purpose of this project is to automate the identification, reporting, and removal of stale devices within a Microsoft Entra ID and Microsoft Intune environment.

The automation leverages Microsoft Graph API, Azure Functions, Azure Blob Storage, and Azure Storage Queues to retrieve device information, collect recovery credentials, and coordinate device lifecycle operations.

The primary objectives are:

- Identify devices that have not signed in within a defined period.
- Retrieve and filter relevant device inventory information.
- Collect BitLocker recovery information.
- Collect Windows LAPS information.
- Export collected information for reporting and auditing.
- Automatically remove stale devices from the tenant.
- Reduce manual administrative overhead associated with device lifecycle management.

## Architecture

The solution consists of four Azure Functions, each responsible for a specific stage of the device lifecycle management process.

### 1. Device Inventory and Filtering

The first function is responsible for retrieving device information and identifying devices that meet the configured stale-device criteria.

**Responsibilities:**

- Connect to Microsoft Graph using Managed Identity.
- Retrieve Microsoft Entra ID device information.
- Evaluate device last sign-in activity.
- Identify devices exceeding the configured stale-device threshold.
- Filter devices based on operating system and other requirements.
- Export filtered device information to Azure Blob Storage.
- Send messages to an Azure Storage Queue to initiate downstream processing.

### 2. BitLocker Recovery Information Collection

The second function is responsible for retrieving BitLocker recovery information associated with identified devices.

**Responsibilities:**

- Retrieve BitLocker recovery information through Microsoft Graph.
- Associate recovery information with the appropriate device records.
- Export collected information to a designated Blob Storage container.
- Maintain recovery information for auditing and potential device recovery requirements.

### 3. Windows LAPS Credential Collection

The third function is responsible for retrieving Windows Local Administrator Password Solution (LAPS) information for supported devices.

**Responsibilities:**

- Retrieve Windows LAPS information through Microsoft Graph.
- Associate collected credentials with the appropriate device records.
- Export collected information to a designated Blob Storage container.
- Preserve credential information for administrative recovery and auditing requirements.

BitLocker and LAPS collection are handled independently to separate sensitive credential-retrieval operations from the primary inventory and cleanup workloads.

### 4. Device Cleanup

The fourth function is responsible for processing devices identified as stale and performing the required lifecycle cleanup operations.

**Responsibilities:**

- Retrieve identified devices from the inventory processing workflow.
- Validate devices against the configured cleanup criteria.
- Remove applicable device records from Microsoft Entra ID.
- Remove applicable managed-device records from Microsoft Intune.
- Record successful and unsuccessful cleanup operations.

Deletion operations incorporate validation to reduce the risk of unintended device removal.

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

**Required Application Settings:**

| Environment Variable | Purpose |
|---|---|
| `InventoryStorageAccountName` | Storage account used for device inventory processing. |
| `InventoryContainerName` | Blob container used for inventory exports. |

Additional environment variables may be introduced as required by individual functions.

## Microsoft Graph API Permissions

The Function App uses Managed Identity authentication to communicate with Microsoft Graph.

The following Microsoft Graph Application permissions are assigned to the Managed Identity for inventory and credential collection operations:

| Permission | Purpose |
|---|---|
| `Device.Read.All` | Read Microsoft Entra ID device information. |
| `BitlockerKey.Read.All` | Retrieve BitLocker recovery information. |
| `DeviceManagementServiceConfig.Read.All` | Read Intune service configuration information. |
| `DeviceLocalCredential.Read.All` | Retrieve Windows LAPS credentials. |

Additional permissions are required for device lifecycle operations, depending on the specific Graph API endpoints being used.

Potential permissions include:

| Permission | Purpose |
|---|---|
| `Device.ReadWrite.All` | Read and modify Microsoft Entra ID device objects. |
| `DeviceManagementManagedDevices.ReadWrite.All` | Read and modify Intune managed-device records. |

All permissions should follow the principle of least privilege and be assigned according to the operations performed by each function.

## Security Considerations

This solution handles sensitive endpoint information, including BitLocker recovery keys and Windows LAPS credentials.

The following security practices should be maintained:

- Use Managed Identity instead of embedded credentials.
- Avoid hardcoding secrets or connection strings.
- Restrict Blob Storage access through Azure RBAC.
- Protect exported credential information with appropriate access controls and retention policies.
- Avoid writing passwords or recovery keys to application logs.
- Assign only the Microsoft Graph permissions required by each workflow.

## Design Considerations

### Independent Function Execution

Separating inventory collection, BitLocker retrieval, LAPS retrieval, and device cleanup allows each workload to execute independently.

This reduces the likelihood of execution timeouts and makes individual functions easier to maintain, troubleshoot, and update.

### Asynchronous Processing

Azure Blob Storage and Azure Storage Queues provide communication between processing stages without requiring all operations to execute within a single function invocation.

This provides greater flexibility when handling larger device inventories and establishes a foundation for scaling individual workloads independently.

### Configuration Management

Environment-specific configuration is maintained through Function App Application Settings, allowing the automation to be deployed across environments without modifying the underlying scripts.

## Disclaimer

This project is intended for administrative endpoint lifecycle management within Microsoft Entra ID and Microsoft Intune environments.

Device deletion and credential collection are sensitive administrative operations. All workflows should be tested in a non-production environment before being deployed against production devices.

Stale-device criteria, credential retention requirements, and recovery procedures should be validated before enabling automated cleanup.
