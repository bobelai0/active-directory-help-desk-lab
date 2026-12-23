# Active Directory Domain and Help Desk Lab

This is a small office network running in VirtualBox. It has a Windows Server 2022 domain controller, two Windows 11 PCs and an osTicket server. The company (Maple Ridge) and all of its employees are made up.

There are two parts to it:

- **The domain:** users, groups, password rules, shared folders and mapped drives, mostly set up with PowerShell scripts.
- **The help desk:** I broke four things on purpose (a locked account, a forgotten password, DNS and DHCP), then worked each one as a ticket. They're written up in [tickets.md](docs/tickets.md).

## The network

```mermaid
flowchart TB
    subgraph lab["VirtualBox internal network, 10.10.10.0/24"]
        DC01["DC01 (10.10.10.10)<br>Windows Server 2022<br>AD DS, DNS, DHCP, file shares"]
        WS01["WS01 (DHCP)<br>Windows 11"]
        WS02["WS02 (DHCP)<br>Windows 11"]
        OST01["OST01 (10.10.10.20)<br>Ubuntu 24.04, osTicket 1.18.5"]
        WS01 --> DC01
        WS02 --> DC01
        WS01 -- tickets.mapleridge.test --> OST01
        OST01 -- DNS --> DC01
    end
    OST01 -. NAT, for updates .-> NET(("Internet"))
```

DC01 and the workstations don't have internet access. The domain is `mapleridge.test`, since `.test` is reserved and can't clash with a real site.

## How the domain is organized

```
mapleridge.test
└── MapleRidge
    ├── Staff            <- "MR Drive Maps" GPO is linked here
    │   ├── Sales
    │   ├── Accounting
    │   └── IT
    ├── Groups           Sales Staff, Accounting Staff, IT Staff, Help Desk
    ├── Workstations     WS01, WS02
    └── Disabled Users   people who left
```

![Active Directory Users and Computers](docs/screenshots/ad-users-and-ous.png)

The full list of users, groups and PCs is in [users-and-computers.txt](evidence/users-and-computers.txt). Luis Ortega is the one I used to test disabling an account.

**Password rules** (GPO linked to the whole domain): at least 12 characters with complexity on, can't reuse the last 10, expires after 90 days. 5 wrong tries locks the account for 15 minutes.

**Drives** (GPO linked to Staff): S: is your department's folder and P: is Public. Which S: you get depends on your group.

**Shared folders:** each department folder can only be opened by that department's group. I tested it with one person from each ([results](evidence/share-permissions.txt)):

| User | Sales | Accounting | IT | Public |
|---|---|---|---|---|
| mholt (Sales) | yes | no | no | yes |
| tbecker (Accounting) | no | yes | no | yes |
| npark (IT) | no | no | yes | yes |

**Help Desk group:** can reset passwords and unlock accounts in the Staff OU, but nothing else. When I tried to reset the Administrator password, change a group, disable a user or create one with that account, all four were [denied](evidence/help-desk-limits.txt).

## Tickets

| Ticket | Problem | Cause | Fix |
|---|---|---|---|
| [0001](docs/tickets.md#0001-account-locked-out) | Can't sign in, account locked | 5 wrong passwords on WS01 (event 4740) | Unlocked the account |
| [0002](docs/tickets.md#0002-forgot-password) | Forgot password | | Temporary password, changed at next sign in |
| [0003](docs/tickets.md#0003-dns-not-working) | Nothing on the network opens | DNS server typed in by hand, and wrong | Set back to automatic |
| [0004](docs/tickets.md#0004-no-ip-address-from-dhcp) | No network at all | DHCP scope was inactive | Turned the scope on and renewed |

![Closed tickets in osTicket](docs/screenshots/osticket-closed-tickets.png)

## Scripts

| Script | What it does |
|---|---|
| [01-install-domain.ps1](scripts/01-install-domain.ps1) | Static IP, roles, new domain |
| [02-setup-dhcp.ps1](scripts/02-setup-dhcp.ps1) | DHCP scope and options, reverse DNS zone |
| [03-create-ous-groups.ps1](scripts/03-create-ous-groups.ps1) | OUs, groups and the Help Desk permissions |
| [04-shares.ps1](scripts/04-shares.ps1) | Shared folders and NTFS permissions |
| [05-group-policy.ps1](scripts/05-group-policy.ps1) | Password policy and drive maps |
| [06-join-workstation.ps1](scripts/06-join-workstation.ps1) | Renames a PC and joins it to the domain |
| [New-LabUsers.ps1](scripts/New-LabUsers.ps1) | Creates users from a [CSV](configs/users.csv), with random temporary passwords |
| [Disable-LabUser.ps1](scripts/Disable-LabUser.ps1) | Disables someone who left, removes their groups and moves them |
| [install-osticket.sh](scripts/install-osticket.sh) | Apache, PHP, MariaDB and osTicket on Ubuntu |

The two user scripts support `-WhatIf`, so you can see what they'd do first. What happened when I tested them is in [script-tests.txt](evidence/script-tests.txt).

## Docs

- [Setup steps](docs/setup.md)
- [Tickets](docs/tickets.md)
- [Problems I ran into building it](docs/troubleshooting.md)

## What's missing

- There's only one domain controller, so if DC01 is off nobody gets DNS or DHCP. A real office would have two.
- osTicket isn't connected to email or to AD. The tickets were typed in as phone calls, and staff have separate osTicket logins.
- The Help Desk group isn't a local admin on the workstations, so for the DNS ticket I used WS01's local admin account. The next thing I'd add is a GPO for that.
