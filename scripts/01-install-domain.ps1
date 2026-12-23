# Run on DC01 as the local Administrator.
# Windows restarts by itself at the end.

param(
    # password for Directory Services Restore Mode, it asks if you don't give one
    [securestring] $DsrmPassword = (Read-Host "DSRM password" -AsSecureString)
)

$ip      = "10.10.10.10"
$domain  = "mapleridge.test"
$netbios = "MAPLERIDGE"

# static IP, and DC01 uses itself for DNS
$nic = Get-NetAdapter | Where-Object Status -eq "Up" | Select-Object -First 1
if (-not (Get-NetIPAddress -IPAddress $ip -ErrorAction SilentlyContinue)) {
    New-NetIPAddress -InterfaceIndex $nic.ifIndex -IPAddress $ip -PrefixLength 24 | Out-Null
}
Set-DnsClientServerAddress -InterfaceIndex $nic.ifIndex -ServerAddresses "127.0.0.1"

Install-WindowsFeature AD-Domain-Services, DNS, DHCP -IncludeManagementTools | Out-Null

Install-ADDSForest -DomainName $domain -DomainNetbiosName $netbios -InstallDns -SafeModeAdministratorPassword $DsrmPassword -Force
