# Tickets

I caused each of these problems on purpose, so the callers and what they said are made up. The errors, commands and fixes are real. Nina Park (npark) is the help desk tech, and she's in the Help Desk group.

## 0001 Account locked out

**Reported:** Megan (mholt) can't sign in to WS01.

![Locked out message](screenshots/ticket-lockout-error.png)

**How I caused it:** typed the wrong password for her account over and over on WS01.

**Diagnosis:** the message says it's locked, but I still wanted to know where the bad passwords came from.

```powershell
Get-ADUser mholt -Properties LockedOut, BadLogonCount
Get-WinEvent -FilterHashtable @{LogName="Security"; Id=4740} -MaxEvents 1
```

LockedOut was True with 5 bad passwords. Event 4740 on DC01 has the name of the PC that caused the lockout, and it was WS01, which is Megan's own PC. If it had been a different PC, it could be someone guessing her password or something with an old one saved.

**Fix:** `Unlock-ADAccount mholt`, run as npark. Her password didn't need to change because she knew it.

**Verified:** LockedOut went to False and she could sign in again. [Full output](../evidence/ticket-0001-lockout.txt)

![Ticket 0001](screenshots/ticket-0001-lockout.png)

## 0002 Forgot password

**Reported:** Tom (tbecker) doesn't remember his password on WS02.

**Diagnosis:** WS02 said the user name or password was incorrect. In AD his account was enabled and not locked, so it really was just the password. PasswordExpired was True because he was still on the first temporary password.

**Fix:** in real life you'd check who's calling before this part. Then, as npark:

```powershell
Set-ADAccountPassword tbecker -Reset -NewPassword $temp
Set-ADUser tbecker -ChangePasswordAtLogon $true
```

**Verified:** Tom signed in with the temporary password, Windows made him pick a new one, and he got his Accounting drive. This way the help desk never knows his real password. [Full output](../evidence/ticket-0002-password-reset.txt)

![Must change password](screenshots/must-change-password.png)
![Ticket 0002](screenshots/ticket-0002-password-reset.png)

## 0003 DNS not working

**Reported:** Megan can't open anything on the network from WS01. Other people are fine.

**How I caused it:** set WS01's DNS server to 10.10.10.99, which doesn't exist.

**Diagnosis:** pinging DC01 by IP worked but pinging it by name didn't, so the network was fine and the problem was DNS. `nslookup` showed which server it was asking:

![DNS failure](screenshots/ticket-dns-failure.png)

It should be 10.10.10.10, which is what DHCP gives out. WS01 was still using DHCP for its address, so only the DNS server had been typed in. I also asked DC01 directly (`Resolve-DnsName dc01.mapleridge.test -Server 10.10.10.10`) and it answered, so the server was fine.

**Fix:** on WS01 as the local admin:

```powershell
Get-NetAdapter | Set-DnsClientServerAddress -ResetServerAddresses
Clear-DnsClientCache
```

**Verified:** names work again, and the ticket site loads. [Full output](../evidence/ticket-0003-dns.txt)

![DNS working](screenshots/ticket-dns-fixed.png)
![Ticket 0003](screenshots/ticket-0003-dns.png)

## 0004 No IP address from DHCP

**Reported:** WS02 has no network at all.

**How I caused it:** set the DHCP scope to inactive on DC01, then released WS02's address.

**Diagnosis:** WS02 had a 169.254 address. Windows gives itself one of those when no DHCP server answers.

![DHCP failure](screenshots/ticket-dhcp-failure.png)

On DC01 the DHCP service was running, so I checked the scope next:

```powershell
Get-Service DHCPServer
Get-DhcpServerv4Scope
```

The scope's state was Inactive. WS01 was still working because it already had a lease, so if this wasn't fixed more PCs would've had the same problem as their leases ran out.

**Fix:** `Set-DhcpServerv4Scope -ScopeId 10.10.10.0 -State Active` on DC01, then `ipconfig /renew` on WS02.

**Verified:** WS02 got 10.10.10.101 back. `net use` still listed the drives as disconnected, so I opened them to make sure, and then they showed OK. [Full output](../evidence/ticket-0004-dhcp.txt)

![DHCP working](screenshots/ticket-dhcp-fixed.png)
![Ticket 0004](screenshots/ticket-0004-dhcp.png)
