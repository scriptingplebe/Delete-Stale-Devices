# Input bindings are passed in via param block.
param($Timer)

# Variable to set number of days for device inactivety
$dt = (Get-Date).AddDays(-180)

Write-Host "Gathering stale devices"

# Get needed stale device info
$staledeviceinfo = Get-MgDevice -All | Where-Object {
	$_.ApproximateLastSignInDateTime -and 
    $_.ApproximateLastSignInDateTime -le $dt
} | select-object -Property Id, DeviceId, TrustType, AccountEnabled, OperatingSystem, DisplayName, ApproximateLastSignInDateTime

Write-Host "COMPLETE: Device discovery"
Write-Host "Devices found: $($staledeviceinfo.Count)"

$AutoPilotDevices = Get-AutopilotDevice

Write-Host "Adding device's AutoPilot info"

# Enrich stale devices with Autopilot information
foreach ($Device in $staledeviceinfo) {

    $AutoPilotMatch = $AutoPilotDevices |
        Where-Object {
            $_.azureActiveDirectoryDeviceId -eq $Device.DeviceId
        } |
        Select-Object -First 1

    $Device | Add-Member -MemberType NoteProperty `
        -Name "HasAutoPilot" `
        -Value ($null -ne $AutoPilotMatch) -Force

    $Device | Add-Member -MemberType NoteProperty `
        -Name "AutoPilotId" `
        -Value $AutoPilotMatch.Id -Force
}

Write-Host "Gathering BitLocker keys and LAPs credentials"

$stalewindowsdeviceinfo = $staledeviceinfo | Where-Object {
    $_.OperatingSystem -eq "Windows"
}

$deviceRecoveryKeys = [System.Collections.Generic.List[object]]::new()
$lapsCredentials    = [System.Collections.Generic.List[object]]::new()

# Export BitLocker keys and LAPS credentials
foreach ($Device in $stalewindowsdeviceinfo) {

    $DeviceName = $Device.DisplayName
    $DeviceId   = $Device.DeviceId

# ==========================================
# BITLOCKER RECOVERY KEYS
# ==========================================

    try {

        $RecoveryKeys = Get-MgInformationProtectionBitlockerRecoveryKey `
            -Filter "deviceId eq '$DeviceId'" `
            -ErrorAction Stop

        if ($RecoveryKeys) {

            foreach ($Key in $RecoveryKeys) {

                $RecoveryKeyValue = Get-MgInformationProtectionBitlockerRecoveryKey `
                    -BitlockerRecoveryKeyId $Key.Id `
                    -Property Key `
                    -ErrorAction Stop

                $deviceRecoveryKeys.Add(
                    [PSCustomObject]@{
                        DeviceName    = $DeviceName
                        DeviceId      = $DeviceId
                        RecoveryKeyId = $Key.Id
                        RecoveryKey   = $RecoveryKeyValue.Key
                    }
                )
            }
        }
        else {

            $deviceRecoveryKeys.Add(
                [PSCustomObject]@{
                    DeviceName    = $DeviceName
                    DeviceId      = $DeviceId
                    RecoveryKeyId = "NoKeyFound"
                    RecoveryKey   = "NoKeyFound"
                }
            )
        }
    }
    catch {

        Write-Warning "BitLocker retrieval failed for $DeviceName : $_"

        $deviceRecoveryKeys.Add(
            [PSCustomObject]@{
                DeviceName    = $DeviceName
                DeviceId      = $DeviceId
                RecoveryKeyId = "RetrievalFailed"
                RecoveryKey   = "RetrievalFailed"
            }
        )
    }


# ==========================================
# WINDOWS LAPS CREDENTIALS
# ==========================================

    try {

        $Laps = Get-MgBetaDirectoryDeviceLocalCredential `
            -DeviceLocalCredentialInfoId $DeviceId `
            -Property Credentials `
            -ErrorAction Stop

        if ($Laps.Credentials) {

            foreach ($Credential in $Laps.Credentials) {

                $PasswordBytes = [Convert]::FromBase64String(
                    $Credential.PasswordBase64
                )

                # Detect UTF-16LE vs UTF-8 encoding
                if (
                    $PasswordBytes.Length -ge 2 -and
                    $PasswordBytes[1] -eq 0
                ) {
                    $Password = [Text.Encoding]::Unicode.GetString(
                        $PasswordBytes
                    )
                }
                else {
                    $Password = [Text.Encoding]::UTF8.GetString(
                        $PasswordBytes
                    )
                }

                $lapsCredentials.Add(
                    [PSCustomObject]@{
                        DeviceName     = $DeviceName
                        DeviceId       = $DeviceId
                        LocalAdminUser = $Credential.AccountName
                        Password       = $Password
                        BackupDateTime = $Credential.BackupDateTime
                    }
                )
            }
        }
        else {

            $lapsCredentials.Add(
                [PSCustomObject]@{
                    DeviceName     = $DeviceName
                    DeviceId       = $DeviceId
                    LocalAdminUser = "NoAccountFound"
                    Password       = "NoPasswordFound"
                    BackupDateTime = $null
                }
            )
        }
    }
    catch {

        Write-Warning "LAPS retrieval failed for $DeviceName : $_"

        $lapsCredentials.Add(
            [PSCustomObject]@{
                DeviceName     = $DeviceName
                DeviceId       = $DeviceId
                LocalAdminUser = "RetrievalFailed"
                Password       = "RetrievalFailed"
                BackupDateTime = $null
            }
        )
    }
}

Write-Host "Exporting CSVs to a blob"

$csvdevicecontent = (
    $staledeviceinfo | ConvertTo-Csv -NoTypeInformation
) -join [Environment]::NewLine

$csvbitlockercontent = (
    $deviceRecoveryKeys | ConvertTo-Csv -NoTypeInformation
) -join [Environment]::NewLine

$csvlapscontent = (
    $LapsCredentials | ConvertTo-Csv -NoTypeInformation
) -join [Environment]::NewLine

# Send info to needed blob
Push-OutputBinding -Name ExportStaleDevices -Value $csvdevicecontent

Push-OutputBinding -Name BitLockerKeys -Value $csvbitlockercontent

Push-OutputBinding -Name LAPS -Value $csvlapscontent

Write-Host "Files were exported"
