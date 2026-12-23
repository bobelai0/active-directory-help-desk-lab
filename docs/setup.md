# Setup

## VMs

| VM | OS | Memory | Disk | Network |
|---|---|---|---|---|
| DC01 | Windows Server 2022 Standard Evaluation (Desktop Experience) | 4 GB | 60 GB | Internal network `adlab` |
| WS01, WS02 | Windows 11 Enterprise LTSC Evaluation | 3 GB each | 64 GB | Internal network `adlab` |
| OST01 | Ubuntu Server 24.04 | 2 GB | 20 GB | NAT, and `adlab` |

All of them have 1 CPU. That and a few other VirtualBox settings came from [problems I had](troubleshooting.md).

WS01 and WS02 are linked clones of one Windows 11 install. I ran sysprep on it before cloning so they wouldn't share the same machine ID.

The Windows evaluations need the internet once to activate. DC01 and the workstations were on NAT for that, and then I moved them to `adlab`.

## Domain controller

Copy the `scripts` and `configs` folders to `C:\lab` on DC01 and open PowerShell as Administrator in `C:\lab\scripts`.

```powershell
.\01-install-domain.ps1
```

It asks for a DSRM password and restarts when it's done. After that, sign in as `MAPLERIDGE\Administrator` and run the rest:

```powershell
.\02-setup-dhcp.ps1
.\03-create-ous-groups.ps1
.\04-shares.ps1
.\05-group-policy.ps1
.\New-LabUsers.ps1 -CsvPath ..\configs\users.csv -WhatIf
.\New-LabUsers.ps1 -CsvPath ..\configs\users.csv
Add-ADGroupMember "Help Desk" npark
```

Scripts 02 to 05 can be run again without making duplicates.

![DHCP scope options](screenshots/dhcp-scope-options.png)

### How the Group Policy script works

PowerShell has a GroupPolicy module, but it can't set password rules or drive maps. The Group Policy editor saves those in files in the SYSVOL share, so the script writes the same files:

- `GptTmpl.inf` for the password and lockout rules
- `Drives.xml` for the drive maps, with a filter on each S: drive so it only applies to one group

It also has to raise the GPO's version number, or the PCs wouldn't know anything changed. Afterwards I read both GPOs back with `Get-GPOReport` to make sure Windows understood them ([gpo-settings.txt](../evidence/gpo-settings.txt)).

The password GPO is linked to the whole domain because account policies for domain users only work from there. It's above the Default Domain Policy, so it wins.

![GPO links](screenshots/gpo-links.png)

### Share and NTFS permissions

When someone opens a folder over the network, both the share permission and the NTFS permission apply and the stricter one wins. I set the share to Change for all signed in users and did the real limiting with NTFS, so there's only one place to look. Inheritance is turned off on each folder, because otherwise the built in Users group could read them all.

## Workstations

Copy `06-join-workstation.ps1` to the PC and run it as a local admin. It checks that it can find the domain in DNS first.

```powershell
.\06-join-workstation.ps1 -Name WS01
```

## osTicket

OST01's lab address is set in [ost01-netplan.yaml](../configs/ost01-netplan.yaml). On DC01, add the DNS names:

```powershell
Add-DnsServerResourceRecordA -ZoneName mapleridge.test -Name ost01 -IPv4Address 10.10.10.20 -CreatePtr
Add-DnsServerResourceRecordCName -ZoneName mapleridge.test -Name tickets -HostNameAlias ost01.mapleridge.test
```

Then on OST01, put `osTicket-v1.18.5.zip` from [osticket.com](https://osticket.com/download/) next to the script and run:

```bash
sudo bash install-osticket.sh
```

Finish it in a browser at `http://tickets.mapleridge.test/setup/`, and then run the two clean up commands that the script prints. In the admin panel I added:

- Two help topics, "Password or Locked Account" and "Network or Internet"
- Ticket numbers that count up from 0001
- An agent account for Nina Park, the help desk tech

## Checking it

- `dcdiag` on DC01 ([results](../evidence/dcdiag.txt))
- `gpresult /r` on a workstation should list MR Password Policy and MR Drive Maps
- Sign in as a new user. You should have to change the password, and a short one gets refused:

![Short password refused](screenshots/password-too-short.png)

- S: and P: should be there. Megan is in Sales and Tom is in Accounting, so they get a different S:

![Megan's drives](screenshots/drive-maps.png)
![Tom's drives](screenshots/drive-maps-accounting.png)
