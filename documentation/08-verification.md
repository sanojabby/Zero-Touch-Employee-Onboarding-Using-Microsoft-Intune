# Step 8 — Verification: three layers, in order

![Windows Autopilot devices with the profile assigned and enrolment still unknown](../screenshots/autopilot-devices-and-vm-hardware.webp)

*The tenant side of the check: records assigned, enrolment still Unknown until a sign-in happens.*

A device can be "in Windows", "in Entra", and "in Intune" independently. Verifying one layer and
assuming the others is how a lab ends up with a screenshot of a desktop and a claim of management.
Check them in this order; the first failure names the broken layer.

## Layer 1 — The tenant (Graph)

```http
# Intune side: is there a managed device?
GET https://graph.microsoft.com/v1.0/deviceManagement/managedDevices
    ?$select=deviceName,operatingSystem,complianceState,enrolledDateTime,lastSyncDateTime,managedDeviceOwnerType

# Entra side: is the object managed, and by which MDM app?
GET https://graph.microsoft.com/v1.0/devices
    ?$filter=displayName eq 'SANO-VM-002'
    &$select=displayName,isManaged,isCompliant,mdmAppId,registrationDateTime,approximateLastSignInDateTime

# Autopilot side: did the record get contacted?
GET https://graph.microsoft.com/beta/deviceManagement/windowsAutopilotDeviceIdentities
    ?$select=serialNumber,enrollmentState,groupTag,lastContactedDateTime,deploymentProfileAssignmentStatus
```

| Layer | Before enrolment | After a completed enrolment |
| --- | --- | --- |
| `managedDevices` | device absent | device present, `enrolledDateTime` set |
| `devices.mdmAppId` | `null` | `0000000a-0000-0000-0000-000000000000` (Intune) |
| `devices.isManaged` | `null` | `true` |
| Autopilot `enrollmentState` | `notContacted` | `enrolled` |
| Autopilot `lastContactedDateTime` | unset | recent timestamp |

`managedDevices` answers reliably; `windowsAutopilotDeviceIdentities` returns **500** intermittently
on this tenant — re-issue the plain query rather than concluding anything from one error.

`scripts/Test-IntuneAutopilotState.ps1` runs all three and prints them as one table.

## Layer 2 — Inside Windows

```cmd
dsregcmd /status
```

| Line | Expected after enrolment | What a wrong value means |
| --- | --- | --- |
| `AzureAdJoined : YES` | present | the sign-in never completed; the device is not in Entra at all |
| `MdmUrl : https://enrollment.manage.microsoft.com/…` | present | joined, but MDM auto-enrolment never ran → MDM user scope (step 3) or licensing |
| `AzureAdPrt : YES` | present | no Primary Refresh Token → the session cannot authenticate the device, and Intune has nothing to enrol with |
| `Device Name` | equals the serial (`SANO-VM-002`) | the profile's `%SERIAL%` template did not apply |

Then the enrolment itself:

```powershell
Get-Service dmwappushservice                     # must be running
reg query "HKLM\SOFTWARE\Microsoft\Enrollments" /s | findstr /i "EnrollmentState ProviderID"
```

A healthy enrolment has a GUID subkey with `ProviderID = MS DM Server` and `EnrollmentState = 1`.
Joined but not enrolled → force one attempt from an elevated prompt:

```cmd
deviceenroller.exe /c /AutoEnrollMDM
```

## Layer 3 — The portal

*Devices → All devices* lists the managed device with its compliance state. *Devices → Enrollment →
Windows Autopilot devices* shows the same serial with **Enrollment status** moved off `Unknown` and
a **Last contacted** time. The portal lags Graph by minutes and can lag by ~15 after a bulk change;
trust Graph first, the portal second.

## Observed state in this lab

| Check | `win11-01` | `win11-02` | `win11-03` |
| --- | --- | --- | --- |
| Autopilot record | `notContacted` | `notContacted` | `notContacted` |
| Profile status | Assigned | Assigned | Assigned |
| Entra object | `SANO-VM-001`, `isManaged: null`, `mdmAppId: null` | none yet | `SANO-VM-003`, `isManaged: null` |
| `dsregcmd` | `AzureAdJoined: YES`, `MdmUrl` empty, `AzureAdPrt: NO` | not reachable (no local account) | not reachable (no local account) |
| In `managedDevices` | no | no | no |

That table is the honest state of the lab: **configuration complete, enrolment pending the one
interactive sign-in**. When the sign-ins are done, replace the rows above — the expected values are
in the two tables earlier in this page.

## Lessons learned

- **Three layers, three truths.** "It is joined" and "it is managed" are different facts stored in
  different services. `AzureAdJoined: YES` with an empty `MdmUrl` is a real, common, and misleading
  state — the device looks fine to the user and is invisible to IT.
- **`AzureAdPrt: NO` is the root cause behind "the device is joined but Intune is empty".** Without a
  PRT there is no device token, so no enrolment can happen, no matter how the profile is configured.
- **Automation reads the same API the portal does, only sooner.** Graph answered in seconds what the
  portal refreshed in minutes; building the check as a script made "did it work?" a one-command
  question instead of a clicking exercise.
- **Intermittent 500s are not evidence.** The Autopilot endpoint failed often enough that treating
  one error as a result would have sent me chasing a non-existent fault.
