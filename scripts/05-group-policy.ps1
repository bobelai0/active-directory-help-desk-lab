# Makes two GPOs:
#   MR Password Policy - password and lockout rules, linked to the domain
#   MR Drive Maps      - S: (department folder) and P: (Public), linked to the Staff OU
#
# The GroupPolicy module can't set password rules or drive maps, so this writes the
# same files that the Group Policy editor would write in SYSVOL.

Import-Module GroupPolicy, ActiveDirectory
$domain = "mapleridge.test"
$root   = "DC=mapleridge,DC=test"
$staff  = "OU=Staff,OU=MapleRidge,$root"

function Get-OrMakeGpo($name, $target) {
    $gpo = Get-GPO -Name $name -ErrorAction SilentlyContinue
    if (-not $gpo) {
        $gpo = New-GPO -Name $name
        New-GPLink -Name $name -Target $target -Order 1 | Out-Null
    }
    $gpo
}

# Tells Windows which extension reads the GPO, and raises the version so computers know it changed
function Update-Gpo($gpo, $side, $extensions) {
    $dn  = "CN={$($gpo.Id)},CN=Policies,CN=System,$root"
    $old = [int](Get-ADObject $dn -Properties versionNumber).versionNumber
    if ($side -eq "Machine") { $new = $old + 1 } else { $new = $old + 65536 }   # user version is the top half
    Set-ADObject $dn -Replace @{ "gPC${side}ExtensionNames" = $extensions; versionNumber = $new }
    Set-Content "\\$domain\SYSVOL\$domain\Policies\{$($gpo.Id)}\GPT.INI" "[General]`r`nVersion=$new`r`n" -Encoding ASCII
}

# --- passwords and lockout ---
$gpo = Get-OrMakeGpo "MR Password Policy" $root
$dir = "\\$domain\SYSVOL\$domain\Policies\{$($gpo.Id)}\Machine\Microsoft\Windows NT\SecEdit"
New-Item $dir -ItemType Directory -Force | Out-Null
@'
[Unicode]
Unicode=yes
[System Access]
MinimumPasswordAge = 1
MaximumPasswordAge = 90
MinimumPasswordLength = 12
PasswordComplexity = 1
PasswordHistorySize = 10
LockoutBadCount = 5
ResetLockoutCount = 15
LockoutDuration = 15
[Version]
signature="$CHICAGO$"
Revision=1
'@ | Set-Content "$dir\GptTmpl.inf" -Encoding Unicode
Update-Gpo $gpo "Machine" "[{827D319E-6EAC-11D2-A4EA-00C04F79F83A}{803E14A0-B4FB-11D0-A0D0-00A0C90F574B}]"

# --- drive maps ---
$gpo = Get-OrMakeGpo "MR Drive Maps" $staff
$dir = "\\$domain\SYSVOL\$domain\Policies\{$($gpo.Id)}\User\Preferences\Drives"
New-Item $dir -ItemType Directory -Force | Out-Null

function Get-DriveXml($letter, $share, $group) {
    $filter = ""
    if ($group) {
        # only map the drive if the user is in this group
        $sid = (Get-ADGroup $group).SID.Value
        $filter = "<Filters><FilterGroup bool=`"AND`" not=`"0`" name=`"MAPLERIDGE\$group`" sid=`"$sid`" userContext=`"1`" primaryGroup=`"0`" localGroup=`"0`"/></Filters>"
    }
    "<Drive clsid=`"{935D1B74-9CB8-4e3c-9914-7DD559B7A417}`" name=`"${letter}:`" status=`"${letter}:`" image=`"2`" uid=`"{$([guid]::NewGuid().ToString().ToUpper())}`" bypassErrors=`"1`">" +
    "<Properties action=`"U`" thisDrive=`"NOCHANGE`" allDrives=`"NOCHANGE`" userName=`"`" path=`"\\dc01\$share`" label=`"$share`" persistent=`"1`" useLetter=`"1`" letter=`"$letter`"/>$filter</Drive>"
}

$xml  = '<?xml version="1.0" encoding="utf-8"?><Drives clsid="{8FDDCC1A-0C3C-43cd-A6B4-71A6DF20DA8C}">'
$xml += Get-DriveXml "S" "Sales"      "Sales Staff"
$xml += Get-DriveXml "S" "Accounting" "Accounting Staff"
$xml += Get-DriveXml "S" "IT"         "IT Staff"
$xml += Get-DriveXml "P" "Public"
$xml += '</Drives>'
Set-Content "$dir\Drives.xml" $xml -Encoding UTF8
Update-Gpo $gpo "User" "[{00000000-0000-0000-0000-000000000000}{2EA1A81B-48E5-45E9-8BB7-A6E3AC170006}][{5794DAFD-BE60-433F-88A2-1A31939AC01F}{2EA1A81B-48E5-45E9-8BB7-A6E3AC170006}]"

gpupdate /target:computer /force
Get-ADDefaultDomainPasswordPolicy
