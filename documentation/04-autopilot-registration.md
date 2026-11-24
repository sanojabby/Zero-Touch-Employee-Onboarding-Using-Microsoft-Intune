# Step 4 — Registering the VMs as Autopilot devices

![AutopilotHash.ps1 open in the editor: it writes the serial number and hardware hash to a CSV](../screenshots/autopilot-hash-script.png)

*The collection half of this step: serial number and hardware hash written to a CSV, ready for import.*

Autopilot starts with a fingerprint. Windows computes a **hardware hash** — a hash of the machine's
firmware identity, including its **system serial number** — and Intune matches that hash at OOBE. No
hash, no Autopilot: the machine falls back to a normal consumer setup, which is exactly what a
wrong serial produces.

Four records, `SANO-VM-001` … `SANO-VM-004`, all **Profile status: Assigned**, **Enrollment status:
Unknown** — imported and waiting for a first contact.

## 1. Give the VM a serial number first

VirtualBox reports a fixed default serial, so three cloned VMs can share one identity. Set it with
the VM **powered off**, and give VirtualBox the 6–8 seconds it needs to release the lock:

```bash
VBoxManage setextradata "win11-02" "VBoxInternal/Devices/pcbios/0/Config/DmiSystemSerial" "SANO-VM-002"
```

The profile names the device `%SERIAL%`, so this string becomes the computer name in Entra and
Intune. Change it *before* exporting the hash, never after.

## 2. Export the hardware hash

From inside Windows (any build, before or after OOBE), in an elevated PowerShell:

```powershell
Install-Script -Name Get-WindowsAutopilotInfo -Force
Get-WindowsAutopilotInfo.ps1 -OutputFile C:\hwid-SANO-VM-002.csv
```

The CSV holds `Device Serial Number, Windows Product ID, Hardware Hash, Group Tag, Assigned User`.
The script also reports the serial it read from firmware — **compare that string with the one you
set in step 1**; a mismatch here is the most common cause of "the device never contacted Autopilot".

## 3. Import

Three routes, all equivalent:

| Route | How |
| --- | --- |
| Portal | *Devices → Enrollment → Windows Autopilot devices → Import* → pick the CSV |
| Graph | `POST /beta/deviceManagement/importedWindowsAutopilotDeviceIdentities` with the hash, then poll the import job |
| Manual | add the hash to the CSV of another machine and import both |

Import is asynchronous: the row appears in a minute or two, and the **Profile status** column stays
empty until a deployment profile is assigned (step 5).

## 4. What the list tells you

| Column | Meaning here |
| --- | --- |
| Serial number | from firmware — the identity Autopilot matches on |
| Manufacturer / Model | `innotek GmbH` / `VirtualBox` — a VM, which is fine for user-driven mode |
| Group tag | free-text label; used for dynamic groups and profile targeting |
| Profile status | **Assigned** = a profile will run at OOBE. Empty = the machine will OOBE as a consumer PC |
| Enrollment status | `Unknown`/`notContacted` until the device boots and contacts the service; then `Enrolled` |

`SANO-VM-001` was imported for a fourth VM that was later rebuilt with a different serial. It now
sits in the list as an **orphan record**: assigned, but no machine will ever produce that hash. That
is normal housekeeping debt, not an error — delete orphans when you notice them.

## Lessons learned

- **The serial is inside the hash.** Editing the serial after import doesn't update the record; it
  silently invalidates it. Order of operations: set serial → export hash → import → assign.
- **A VM is a legitimate Autopilot device for user-driven mode.** Microsoft's limitation is only
  about *attestation* (self-deploying mode, step 10). Registration and user-driven enrolment work
  normally, and the record even shows Manufacturer `innotek GmbH`, which is a useful sanity check.
- **"Profile status: Assigned" is the single most useful column in the list.** It confirms the whole
  registration half of the chain in one glance, independent of whether a device has booted yet.
- **Import is async and quietly idempotent.** Re-importing the same hash does not duplicate the
  record; it updates it. That makes "re-import and re-assign" a safe repair step.
- **Orphans accumulate.** Every rebuild with a new serial leaves a record behind. Budget a cleanup
  pass, or target profiles by group tag instead of letting dead records inherit the assignment.
