# Makes the OUs and security groups. Safe to run again.

$root = "DC=mapleridge,DC=test"
$base = "OU=MapleRidge,$root"

function Add-OU($name, $path) {
    if (-not (Get-ADOrganizationalUnit -Filter "Name -eq '$name'" -SearchBase $path -SearchScope OneLevel)) {
        New-ADOrganizationalUnit -Name $name -Path $path
        Write-Host "made OU $name"
    }
}

function Add-Group($name, $about) {
    if (-not (Get-ADGroup -Filter "Name -eq '$name'")) {
        New-ADGroup -Name $name -GroupScope Global -GroupCategory Security -Path "OU=Groups,$base" -Description $about
        Write-Host "made group $name"
    }
}

Add-OU "MapleRidge" $root
Add-OU "Staff" $base
Add-OU "Groups" $base
Add-OU "Workstations" $base
Add-OU "Disabled Users" $base

foreach ($dept in "Sales", "Accounting", "IT") {
    Add-OU $dept "OU=Staff,$base"
    Add-Group "$dept Staff" "Everyone in $dept"
}
Add-Group "Help Desk" "Can reset passwords and unlock accounts in the Staff OU"

# Let the Help Desk group reset passwords and unlock accounts for staff, without making them admins
$staff = "OU=Staff,$base"
dsacls $staff /I:S /G "MAPLERIDGE\Help Desk:CA;Reset Password;user" | Out-Null
dsacls $staff /I:S /G "MAPLERIDGE\Help Desk:RPWP;pwdLastSet;user"   | Out-Null
dsacls $staff /I:S /G "MAPLERIDGE\Help Desk:RPWP;lockoutTime;user"  | Out-Null
