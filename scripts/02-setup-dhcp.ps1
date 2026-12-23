# Run on DC01 after the domain is up.

$server = "dc01.mapleridge.test"
$scope  = "10.10.10.0"

# a DHCP server has to be authorized in AD or it won't hand out addresses
if (-not (Get-DhcpServerInDC | Where-Object DnsName -eq $server)) {
    Add-DhcpServerInDC -DnsName $server -IPAddress 10.10.10.10
}
Add-DhcpServerSecurityGroup

if (-not (Get-DhcpServerv4Scope -ErrorAction SilentlyContinue | Where-Object ScopeId -eq $scope)) {
    Add-DhcpServerv4Scope -Name "Office" -StartRange 10.10.10.100 -EndRange 10.10.10.150 -SubnetMask 255.255.255.0 -State Active
}

# there is no router option because the lab network doesn't go anywhere
Set-DhcpServerv4OptionValue -ScopeId $scope -DnsServer 10.10.10.10 -DnsDomain "mapleridge.test"

# reverse zone so nslookup shows names instead of "Unknown"
if (-not (Get-DnsServerZone -Name "10.10.10.in-addr.arpa" -ErrorAction SilentlyContinue)) {
    Add-DnsServerPrimaryZone -NetworkId "10.10.10.0/24" -ReplicationScope Domain
}
if (-not (Get-DnsServerResourceRecord -ZoneName "10.10.10.in-addr.arpa" -Name "10" -RRType Ptr -ErrorAction SilentlyContinue)) {
    Add-DnsServerResourceRecordPtr -ZoneName "10.10.10.in-addr.arpa" -Name "10" -PtrDomainName $server
}

# clears the "finish DHCP setup" flag in Server Manager
Set-ItemProperty "HKLM:\SOFTWARE\Microsoft\ServerManager\Roles\12" -Name ConfigurationState -Value 2
Restart-Service DHCPServer

Get-DhcpServerv4Scope
Get-DhcpServerv4OptionValue -ScopeId $scope
