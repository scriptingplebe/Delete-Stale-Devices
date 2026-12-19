$ErrorActionPreference = 'Stop'

# Import Microsoft Graph
Import-Module Microsoft.Graph.Authentication -ErrorAction Stop
Import-Module Microsoft.Graph.Identity.DirectoryManagement -ErrorAction Stop
Import-Module Microsoft.Graph.Identity.SignIns -ErrorAction Stop
Import-Module Microsoft.Graph.Beta.Identity.DirectoryManagement -ErrorAction Stop

# Connect to Microsoft Graph using System-Assigned Managed Identity
Connect-MgGraph -Identity -NoWelcome -ErrorAction Stop

# Connect to Azure using System-Assigned Managed Identity
Disable-AzContextAutosave -Scope Process
Connect-AzAccount -Identity -ErrorAction Stop

# Verify connections
Write-Host "Microsoft Graph:"
Get-MgContext | Select-Object TenantId, ClientId, AuthType

Write-Host "Azure:"
Get-AzContext | Select-Object Account, Tenant, Subscription
