<#
For when someone leaves. Disables the account instead of deleting it, so it can be undone.
    .\Disable-LabUser.ps1 -Username lortega -WhatIf
    .\Disable-LabUser.ps1 -Username lortega
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)] [string] $Username
)

$ErrorActionPreference = "Stop"   # without this it kept going after "user not found"
Import-Module ActiveDirectory
$disabledOU = "OU=Disabled Users,OU=MapleRidge,DC=mapleridge,DC=test"
$staffOU    = "OU=Staff,OU=MapleRidge,DC=mapleridge,DC=test"

$user = Get-ADUser -Identity $Username -Properties MemberOf

# only touch normal staff accounts, not Administrator or service accounts
if ($user.DistinguishedName -notlike "*,$staffOU") {
    throw "$Username is not in the Staff OU, so I'm not changing it."
}

if ($PSCmdlet.ShouldProcess($Username, "Disable, remove from groups and move to Disabled Users")) {
    Disable-ADAccount $user

    # keep a note of the old groups on the account in case the person comes back
    $groups = $user.MemberOf | ForEach-Object { (Get-ADGroup $_).Name }
    Set-ADUser $user -Description "Disabled. Was in: $($groups -join ', ')"
    foreach ($g in $user.MemberOf) {
        Remove-ADGroupMember -Identity $g -Members $user -Confirm:$false
    }

    Move-ADObject $user -TargetPath $disabledOU
    Get-ADUser $Username -Properties Description, MemberOf |
        Select-Object SamAccountName, Enabled, Description, @{n="GroupsLeft"; e={$_.MemberOf.Count}}, DistinguishedName
}
