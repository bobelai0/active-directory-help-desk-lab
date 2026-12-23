# Problems I ran into

These are the real problems from building the lab. The help desk tickets are separate because I caused those on purpose.

My PC also runs Hyper-V, so VirtualBox has to run on top of it instead of using the CPU directly. I think that's behind most of the freezing.

| Problem | What I found | Fix |
|---|---|---|
| VirtualBox wouldn't install | It needs the Visual C++ runtime | Installed that first |
| Server 2022 setup said it couldn't find the license terms | VirtualBox's automatic install file has an empty product key in it, and the evaluation version doesn't take a key | Took the key section out of a copy of the file |
| VMs hung while starting | It happened with 2 CPUs | Used 1 CPU |
| Windows setup got stuck copying files | The VirtualBox log showed cancelled TRIM requests | Turned off TRIM on the virtual disks and reinstalled |
| VMs were very slow and the log showed the disk controller resetting | | Turned on "Use Host I/O Cache" |
| Sysprep failed on Windows 11 | BitLocker device encryption had turned itself on | Decrypted the drive and ran sysprep again |
| DC01 froze, then crashed with DPC_WATCHDOG_VIOLATION | Both times it was using the internet through the NAT adapter | Set the paravirtualization interface to None and kept DC01 on the internal network. I copied 800 MB between DC01 and WS01 afterwards and both stayed up |
| WS01 froze | I had switched its network from NAT to internal while it was running | Shut VMs down before changing the network |
| Taking a snapshot of DC01 while it was running was going to take hours | | Took snapshots with the VMs off, which takes seconds |

## dcdiag errors

Running all of `dcdiag` on DC01 fails two tests, DFSREvent and SystemLog. They don't test anything directly, they just look for errors in the event logs from the last 24 hours. The SystemLog ones were all from the first restart after making the domain, when DHCP was running but hadn't been authorized in AD yet. `02-setup-dhcp.ps1` does that part. I skipped those two and the rest [passed](../evidence/dcdiag.txt).

## A mistake in my script

`Disable-LabUser.ps1` gave the wrong error if you typed a name that doesn't exist. It said the user wasn't in the Staff OU instead of saying there's no such user. I had `-ErrorAction Stop` on `Get-ADUser`, but the script kept going to the next check anyway. Setting `$ErrorActionPreference = "Stop"` at the top fixed it.
