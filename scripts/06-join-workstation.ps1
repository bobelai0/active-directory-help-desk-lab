# Run on a Windows 11 workstation as a local admin. Restarts when it's done.
#     .\06-join-workstation.ps1 -Name WS01

param(
    [Parameter(Mandatory)] [string] $Name,
    [pscredential] $Credential = (Get-Credential "MAPLERIDGE\Administrator")
)

# the address and DNS server come from DHCP on DC01, so check those first
if (-not (Resolve-DnsName "_ldap._tcp.dc._msdcs.mapleridge.test" -Type SRV -ErrorAction SilentlyContinue)) {
    throw "Can't find the domain. Check that this PC got an address from DC01 (ipconfig /all)."
}

$join = @{
    DomainName = "mapleridge.test"
    OUPath     = "OU=Workstations,OU=MapleRidge,DC=mapleridge,DC=test"
    Credential = $Credential
}
if ($env:COMPUTERNAME -ne $Name) { $join.NewName = $Name }

Add-Computer @join -Restart
