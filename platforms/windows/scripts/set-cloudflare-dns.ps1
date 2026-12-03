# Points Windows DNS at Cloudflare (1.1.1.1, with 1.0.0.1 as backup and the
# matching IPv6 addresses) on every connected physical network adapter.
#
# Runs as SYSTEM from the "Windows - DNS uses Cloudflare 1.1.1.1" policy,
# which excludes the "AWS Windows instances" label. Safe to run repeatedly.
#
# Skips (and exits 1 so it shows in Fleet):
#   - AWS EC2 instances, which need the VPC resolver.
#   - Domain-joined computers, which need the domain controllers for DNS.
#
# To undo on a computer: Set-DnsClientServerAddress -InterfaceIndex <n> -ResetServerAddresses

$ErrorActionPreference = 'Stop'

$Servers = @('1.1.1.1', '1.0.0.1', '2606:4700:4700::1111', '2606:4700:4700::1001')

$cs = Get-CimInstance -ClassName Win32_ComputerSystem
if ($cs.Manufacturer -eq 'Amazon EC2') {
    Write-Output 'This is an AWS EC2 instance; leaving DNS unchanged.'
    exit 1
}
if ($cs.PartOfDomain) {
    Write-Output "This computer is joined to domain '$($cs.Domain)' and needs its domain controllers for DNS; leaving DNS unchanged."
    exit 1
}

$adapters = @(Get-NetAdapter -Physical | Where-Object Status -eq 'Up')
if ($adapters.Count -eq 0) {
    Write-Output 'No connected physical network adapters; nothing to change.'
    exit 0
}

$failed = 0
foreach ($a in $adapters) {
    $current = @(Get-DnsClientServerAddress -InterfaceIndex $a.ifIndex -ErrorAction SilentlyContinue |
        ForEach-Object { $_.ServerAddresses })
    if ((($current | Where-Object { $_ -match '\.' }) -join ',') -eq '1.1.1.1,1.0.0.1') {
        Write-Output "$($a.Name): already using Cloudflare DNS"
        continue
    }
    try {
        Set-DnsClientServerAddress -InterfaceIndex $a.ifIndex -ServerAddresses $Servers
        Write-Output "$($a.Name): DNS changed from '$($current -join ', ')' to '$($Servers -join ', ')'"
    } catch {
        Write-Output "$($a.Name): failed to set DNS: $($_.Exception.Message)"
        $failed++
    }
}

Clear-DnsClientCache
if ($failed -gt 0) { exit 1 }
Write-Output 'Cloudflare DNS is set.'
exit 0
