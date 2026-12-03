# Renames an AWS EC2 Windows instance to its instance ID (for example
# i-0123456789abcdef0).
#
# Reads the instance ID from the EC2 instance metadata service (IMDSv2,
# falling back to IMDSv1), then sets the computer's DNS host name with
# SetComputerNameEx. Windows limits the NetBIOS name to 15 characters, so
# that name is truncated; the full instance ID is the host name.
#
# The new name takes effect after the next restart. This script does NOT
# restart the instance.
#
# Runs as SYSTEM from the "Windows - AWS instance named after its instance ID"
# policy, which only targets the "AWS Windows instances" label. Safe to run
# repeatedly. Domain-joined instances are skipped, because renaming them also
# needs to rename the computer account in Active Directory.

$ErrorActionPreference = 'Stop'

# 1. Get the instance ID.
$imds = 'http://169.254.169.254/latest'
$instanceId = $null
try {
    $token = Invoke-RestMethod -Method Put -Uri "$imds/api/token" -Headers @{ 'X-aws-ec2-metadata-token-ttl-seconds' = '300' } -TimeoutSec 5 -UseBasicParsing
    $instanceId = Invoke-RestMethod -Uri "$imds/meta-data/instance-id" -Headers @{ 'X-aws-ec2-metadata-token' = $token } -TimeoutSec 5 -UseBasicParsing
} catch {
    try {
        $instanceId = Invoke-RestMethod -Uri "$imds/meta-data/instance-id" -TimeoutSec 5 -UseBasicParsing
    } catch {
        Write-Output "Couldn't reach the EC2 instance metadata service: $($_.Exception.Message)"
        exit 1
    }
}
$instanceId = "$instanceId".Trim().ToLower()
if ($instanceId -notmatch '^i-[0-9a-f]{8,17}$') {
    Write-Output "Unexpected instance ID from metadata: '$instanceId'"
    exit 1
}
Write-Output "Instance ID: $instanceId"

# 2. Skip domain-joined instances.
$cs = Get-CimInstance -ClassName Win32_ComputerSystem
if ($cs.PartOfDomain) {
    Write-Output "This instance is joined to domain '$($cs.Domain)'. Rename it with domain credentials instead; skipping."
    exit 1
}

# 3. Already named, or already renamed and waiting for a restart?
$tcpip   = 'HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters'
$current = (Get-ItemProperty -Path $tcpip -Name 'Hostname').Hostname
$pending = (Get-ItemProperty -Path $tcpip -Name 'NV Hostname' -ErrorAction SilentlyContinue).'NV Hostname'
if ($current -ieq $instanceId) {
    Write-Output "Host name is already $instanceId."
    exit 0
}
if ($pending -ieq $instanceId) {
    Write-Output "Already renamed to $instanceId; waiting for a restart (current name: $current)."
    exit 0
}

# 4. Rename (DNS host name; Windows derives and truncates the NetBIOS name).
Add-Type -Namespace Fleet -Name Win32 -MemberDefinition @'
[DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
public static extern bool SetComputerNameEx(int nameType, string lpBuffer);
'@
$ComputerNamePhysicalDnsHostname = 5
if (-not [Fleet.Win32]::SetComputerNameEx($ComputerNamePhysicalDnsHostname, $instanceId)) {
    $err = [Runtime.InteropServices.Marshal]::GetLastWin32Error()
    Write-Output "SetComputerNameEx failed with Win32 error $err"
    exit 1
}
Write-Output "Renamed $current to $instanceId. Restart the instance to apply the new name."
exit 0
