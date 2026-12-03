# Turns off Bluetooth file sharing (the built-in Bluetooth File Transfer
# wizard, fsquirt.exe) on Windows.
#
# Uses the method Microsoft documents for unhooking Fsquirt.exe:
#   https://learn.microsoft.com/windows-hardware/drivers/bluetooth/bluetooth-user-interface
#   1. DWORD DisableFsquirt = 1 under HKLM\SYSTEM\CurrentControlSet\Services\BTHPORT\Parameters
#   2. fsquirt.exe -UnRegister (or a reboot)
# It also removes the "Bluetooth device" entry from each user's Send To menu.
#
# Runs as SYSTEM from the "Windows - Bluetooth file sharing disabled" policy.
# Safe to run repeatedly.
#
# To reverse: delete the DisableFsquirt value, then run "fsquirt.exe -Register"
# or reboot.

$ErrorActionPreference = 'Stop'

$keyPath   = 'HKLM:\SYSTEM\CurrentControlSet\Services\BTHPORT\Parameters'
$valueName = 'DisableFsquirt'

try {
    if (-not (Test-Path $keyPath)) {
        New-Item -Path $keyPath -Force | Out-Null
        Write-Output "Created $keyPath"
    }
    New-ItemProperty -Path $keyPath -Name $valueName -PropertyType DWord -Value 1 -Force | Out-Null
    Write-Output "Set $valueName = 1"
} catch {
    Write-Output "Failed to set $valueName`: $($_.Exception.Message)"
    exit 1
}

# Unregister the wizard now so a reboot isn't needed. fsquirt.exe isn't
# present on every edition (for example, some Windows Server builds).
$fsquirt = Join-Path $env:SystemRoot 'System32\fsquirt.exe'
if (Test-Path $fsquirt) {
    try {
        $proc = Start-Process -FilePath $fsquirt -ArgumentList '-UnRegister' -WindowStyle Hidden -PassThru
        if (-not $proc.WaitForExit(60000)) {
            $proc.Kill()
            Write-Output 'fsquirt.exe -UnRegister did not finish in 60 seconds; the change takes effect at next reboot.'
        } else {
            Write-Output "Ran fsquirt.exe -UnRegister (exit code $($proc.ExitCode))"
        }
    } catch {
        Write-Output "Could not run fsquirt.exe -UnRegister: $($_.Exception.Message). The change takes effect at next reboot."
    }
} else {
    Write-Output 'fsquirt.exe not found; nothing to unregister.'
}

# Remove the Send To shortcut from every profile, including Default so new
# users don't get it.
$profileRoot = Split-Path $env:PUBLIC -Parent
Get-ChildItem -Path $profileRoot -Directory -Force -ErrorAction SilentlyContinue | ForEach-Object {
    $shortcut = Join-Path $_.FullName 'AppData\Roaming\Microsoft\Windows\SendTo\Bluetooth File Transfer.LNK'
    if (Test-Path -LiteralPath $shortcut) {
        try {
            Remove-Item -LiteralPath $shortcut -Force
            Write-Output "Removed Send To shortcut for $($_.Name)"
        } catch {
            Write-Output "Could not remove Send To shortcut for $($_.Name): $($_.Exception.Message)"
        }
    }
}

# Confirm the setting the policy checks.
$current = (Get-ItemProperty -Path $keyPath -Name $valueName -ErrorAction SilentlyContinue).$valueName
if ($current -ne 1) {
    Write-Output "$valueName is '$current' after remediation"
    exit 1
}
Write-Output 'Bluetooth file sharing is disabled.'
exit 0
