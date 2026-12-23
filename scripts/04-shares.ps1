# Makes the shared folders on DC01 and sets who can use them.
# The share permission is wide (Change) and the NTFS permissions do the real limiting.

$root  = "C:\Shares"
$depts = "Sales", "Accounting", "IT"

New-Item $root -ItemType Directory -Force | Out-Null

function Set-Folder($name, $groups) {
    $path = "$root\$name"
    New-Item $path -ItemType Directory -Force | Out-Null

    # stop inheriting from C:\ (otherwise the built in Users group can read everything)
    icacls $path /inheritance:r /grant:r "SYSTEM:(OI)(CI)F" "BUILTIN\Administrators:(OI)(CI)F" | Out-Null
    foreach ($g in $groups) {
        icacls $path /grant:r "MAPLERIDGE\${g}:(OI)(CI)M" | Out-Null
    }

    if (-not (Get-SmbShare -Name $name -ErrorAction SilentlyContinue)) {
        New-SmbShare -Name $name -Path $path -ChangeAccess "Authenticated Users" -FullAccess "Administrators" -FolderEnumerationMode AccessBased | Out-Null
    }
}

foreach ($d in $depts) { Set-Folder $d @("$d Staff") }
Set-Folder "Public" ($depts | ForEach-Object { "$_ Staff" })

foreach ($name in $depts + "Public") { icacls "$root\$name" }
