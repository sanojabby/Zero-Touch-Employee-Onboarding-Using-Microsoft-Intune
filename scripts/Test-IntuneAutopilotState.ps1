#Requires -Version 5.1
<#
.SYNOPSIS
    Reports whether the lab VMs have contacted Autopilot and enrolled in Intune.

.DESCRIPTION
    Reads the same three layers described in documentation/08-verification.md:
      1. Autopilot device identities  (registration + enrolment state)
      2. Entra devices                (isManaged / mdmAppId)
      3. Intune managed devices       (the device count shown in the portal)

    Read-only. Requires the Microsoft.Graph module and an account with
    DeviceManagementManagedDevices.Read.All, Device.Read.All and
    DeviceManagementServiceConfig.Read.All.

.EXAMPLE
    ./Test-IntuneAutopilotState.ps1
#>
param(
    [string]$TenantId  = '8d6c3380-7cee-4409-a010-0603dcfa0540',
    [string]$ProfileId = '42be4683-dadb-4b62-a336-c122e185c8f9'
)

$ErrorActionPreference = 'Stop'
Import-Module Microsoft.Graph.Authentication -ErrorAction Stop

Connect-MgGraph -TenantId $TenantId -NoWelcome -Scopes `
    'DeviceManagementManagedDevices.Read.All',
    'Device.Read.All',
    'DeviceManagementServiceConfig.Read.All'

function Get-GraphValue {
    param([string]$Uri)
    # The Autopilot endpoint returns 500 intermittently on this tenant: retry, do not conclude.
    for ($attempt = 1; $attempt -le 3; $attempt++) {
        try { return (Invoke-MgGraphRequest -Method GET -Uri $Uri).value }
        catch {
            if ($attempt -eq 3) { throw }
            Write-Warning "Retry $attempt for $Uri : $($_.Exception.Message)"
            Start-Sleep -Seconds 3
        }
    }
}

Write-Host "`n== 1. Autopilot device identities ==" -ForegroundColor Cyan
Get-GraphValue 'https://graph.microsoft.com/beta/deviceManagement/windowsAutopilotDeviceIdentities?$select=serialNumber,manufacturer,model,enrollmentState,deploymentProfileAssignmentStatus,lastContactedDateTime,groupTag' |
    Select-Object serialNumber, model, enrollmentState, deploymentProfileAssignmentStatus, lastContactedDateTime |
    Sort-Object serialNumber |
    Format-Table -AutoSize

Write-Host "== 2. Deployment profile and its assignment ==" -ForegroundColor Cyan
$profile = Invoke-MgGraphRequest -Method GET -Uri "https://graph.microsoft.com/beta/deviceManagement/windowsAutopilotDeploymentProfiles/$ProfileId"
[pscustomobject]@{
    displayName        = $profile.displayName
    type               = $profile.'@odata.type'
    deviceNameTemplate = $profile.deviceNameTemplate
    preprovisioning    = $profile.preprovisioningAllowed
} | Format-List

Get-GraphValue "https://graph.microsoft.com/beta/deviceManagement/windowsAutopilotDeploymentProfiles/$ProfileId/assignments" |
    Select-Object id, source, target |
    Format-List

Write-Host "== 3. Entra devices (lab serials) ==" -ForegroundColor Cyan
Get-GraphValue "https://graph.microsoft.com/v1.0/devices?`$select=displayName,isManaged,isCompliant,mdmAppId,registrationDateTime,approximateLastSignInDateTime" |
    Where-Object { $_.displayName -like 'SANO-VM-*' -or $_.displayName -like 'win11-*' } |
    Sort-Object displayName |
    Format-Table displayName, isManaged, mdmAppId, registrationDateTime -AutoSize

Write-Host "== 4. Intune managed devices ==" -ForegroundColor Cyan
$managed = Get-GraphValue 'https://graph.microsoft.com/v1.0/deviceManagement/managedDevices?$select=deviceName,operatingSystem,complianceState,enrolledDateTime,lastSyncDateTime,managedDeviceOwnerType'
if ($managed) {
    $managed | Format-Table deviceName, operatingSystem, complianceState, enrolledDateTime -AutoSize
} else {
    Write-Warning '0 managed devices. Expected until each VM completes its interactive sign-in (documentation/07-oobe-and-enrolment.md).'
}

Write-Host "`nManaged device count: $($managed.Count)" -ForegroundColor Yellow
Write-Host 'Interpreting the output: documentation/08-verification.md' -ForegroundColor DarkGray
