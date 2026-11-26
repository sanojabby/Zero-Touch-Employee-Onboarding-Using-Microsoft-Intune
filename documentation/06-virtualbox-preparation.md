# Step 6 — Preparing the VirtualBox VMs

![The same photo: VirtualBox details show EFI, piix3 and no TPM device](../screenshots/autopilot-devices-and-vm-hardware.webp)

*The VM details pane: innotek GmbH, piix3, EFI, Secure Boot off - and no TPM row at all.*

The details pane above is the honest baseline of this lab: **BIOS Vendor `innotek GmbH`, Chipset
`piix3`, Firmware `EFI`, Secure Boot `off`, 4096 MB RAM** — and no TPM device anywhere in the list,
which is the fact that decides step 10.

## What each VM needs

| Requirement | Why | Check |
| --- | --- | --- |
| Windows 11 **Pro** | Home cannot Entra-join and cannot enrol in Intune | `winver`, or edition in *Settings → System → About* |
| Unique DMI system serial | `%SERIAL%` naming, and the hash must match the record | `VBoxManage getextradata "<vm>" enumerate` shows `DmiSystemSerial` |
| EFI firmware | Windows 11 requirement; also what Autopilot expects to read | details pane: `Firmware: EFI` |
| Working outbound network | OOBE must reach `login.microsoftonline.com`, `enrollment.manage.microsoft.com`, `enterpriseenrollment.manage.microsoft.com` | DNS + HTTPS from the VM |
| NAT or bridged adapter with internet | NAT is fine and simplest | `ping` / browser at OOBE |
| 4 GB RAM, 2 vCPU, 64 GB disk | Windows 11 minimum in practice | details pane |

## Commands used

```bash
# 1. Serial (VM powered off, then wait 6-8 s before the next command)
VBoxManage setextradata "win11-02" "VBoxInternal/Devices/pcbios/0/Config/DmiSystemSerial" "SANO-VM-002"

# 2. Read the firmware settings back — the only trustworthy source
VBoxManage showvminfo "win11-02" | grep -Ei 'Firmware|Chipset|SecureBoot|TPM|Memory size'

# 3. Boot from the Windows 11 ISO once
VBoxManage modifyvm "win11-02" --boot1 dvd --boot2 disk
VBoxManage storageattach "win11-02" --storagectl "IDE" --port 0 --device 0 --type dvddrive \
  --medium "/path/to/Win11_25H2_English_x64_v2.iso"

# 4. At the first reboot, flip back so the installed OS boots
VBoxManage modifyvm "win11-02" --boot1 disk
```

Observed on this host (VirtualBox 7.2.14 r174565): `Firmware: EFI`, `Chipset: piix3`,
`SecureBoot: off`, and **no `tpmtype` key at all** in `showvminfo` — there is no TPM device, not
even an emulated one.

## Install choices that matter

- **"I don't have a product key"** → choose edition **Pro**.
- **Custom install**, delete the old partitions, install to the unallocated space. Upgrade installs
  carry the old hardware hash and the old Entra registration with them.
- **Do not sign in with a Microsoft account at OOBE.** Use *Set up for work or school* /
  *Domain join instead* — a personal sign-in registers the device in Entra as *unmanaged*, which is
  the exact state step 8 warns about.
- If the VM boots its old disk after attaching the ISO: power off, delete `<vm>.nvram`, boot again,
  and press a key immediately at *Press any key to boot from CD or DVD*.

## VirtualBox behaviour worth knowing

| Behaviour | Consequence |
| --- | --- |
| `modifyvm` on a running/locked VM fails with *machine is already locked for a session* | power off **and wait 6–8 s** between commands |
| `guestcontrol` requires a local account in the guest | useless during OOBE (no account exists yet) — see step 7 for the keyboard route |
| `keyboardputstring` drops leading characters | send text in short chunks and verify each field on screen |

## Lessons learned

- **Firmware is the only source of truth for the serial.** `showvminfo` and the details pane agree;
  anything else (a note, a spreadsheet, my memory) does not.
- **Upgrade-installing Windows is the wrong repair.** It preserves the old hash and the old Entra
  object, so you debug a broken registration instead of testing a clean one. Always clean install
  when a device has ever been registered.
- **Check for a TPM before you plan around one.** One `showvminfo | grep -i tpm` would have saved me
  the entire self-deploying experiment (step 10). The finding is trivial; the assumption was
  expensive.
- **VirtualBox locks are real.** The 6–8 second wait after power-off is not superstition; without it
  the next `VBoxManage` call fails and the scripted sequence half-completes.
