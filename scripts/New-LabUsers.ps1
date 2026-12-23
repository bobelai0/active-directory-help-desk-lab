<#
Creates users from a CSV file.
    .\New-LabUsers.ps1 -CsvPath ..\configs\users.csv -WhatIf
    .\New-LabUsers.ps1 -CsvPath ..\configs\users.csv

The temporary passwords only show up on the screen. Users have to change them the first time they log in.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)] [string] $CsvPath
)

Import-Module ActiveDirectory
$base   = "OU=Staff,OU=MapleRidge,DC=mapleridge,DC=test"
$domain = "mapleridge.test"

function New-TempPassword {
    # skips characters that are easy to mix up over the phone, like 0/O and 1/l
    $sets  = "ABCDEFGHJKMNPQRSTUVWXYZ", "abcdefghjkmnpqrstuvwxyz", "23456789", "!#%+?"
    $rng   = [System.Security.Cryptography.RandomNumberGenerator]::Create()
    $bytes = New-Object byte[] 14
    $rng.GetBytes($bytes)
    $chars = for ($i = 0; $i -lt 14; $i++) {
        $set = $sets[$i % 4]      # goes through each set in turn, so the password always has all 4 kinds
        $set[$bytes[$i] % $set.Length]
    }
    -join $chars
}

foreach ($row in Import-Csv $CsvPath) {
    $user = $row.Username.Trim().ToLower()

    if (-not $user -or -not $row.FirstName -or -not $row.LastName) {
        Write-Warning "Skipping a row with missing info: $($row | ConvertTo-Csv -NoTypeInformation | Select-Object -Last 1)"
        continue
    }
    if (Get-ADUser -Filter "SamAccountName -eq '$user'") {
        Write-Warning "$user already exists, skipping"
        continue
    }

    $ou    = "OU=$($row.Department),$base"
    $group = "$($row.Department) Staff"
    if (-not (Get-ADOrganizationalUnit -Filter "DistinguishedName -eq '$ou'")) {
        Write-Warning "No OU for department '$($row.Department)', skipping $user"
        continue
    }

    if ($PSCmdlet.ShouldProcess($user, "Create user in $($row.Department)")) {
        $password = New-TempPassword
        $settings = @{
            Name                  = "$($row.FirstName) $($row.LastName)"
            GivenName             = $row.FirstName
            Surname               = $row.LastName
            DisplayName           = "$($row.FirstName) $($row.LastName)"
            SamAccountName        = $user
            UserPrincipalName     = "$user@$domain"
            Department            = $row.Department
            Title                 = $row.Title
            Path                  = $ou
            AccountPassword       = ConvertTo-SecureString $password -AsPlainText -Force
            ChangePasswordAtLogon = $true
            Enabled               = $true
        }
        try {
            New-ADUser @settings -ErrorAction Stop
            Add-ADGroupMember -Identity $group -Members $user -ErrorAction Stop
            [pscustomobject]@{ Username = $user; Department = $row.Department; TempPassword = $password }
        }
        catch {
            Write-Warning "Problem with ${user}: $($_.Exception.Message)"
        }
    }
}
