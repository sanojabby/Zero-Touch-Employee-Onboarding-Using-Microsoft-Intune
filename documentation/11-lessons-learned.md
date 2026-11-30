# Step 11 — Lessons learned, all in one place

![The Autopilot sign-in page on the virtual machine](../screenshots/autopilot-oobe-work-or-school.png)

*The page the whole project turns on: Windows is ready to be set up for the organisation, and waits for the employee.*

The short version of this lab, for whoever reads only one page.

## About the tenant

- **MDM authority and MDM user scope are separate switches.** A tenant can pass every "Intune is
  enabled" check and still enrol nothing, because the scope is `none` — the default in a fresh
  tenant. Check `mobileDeviceManagementPolicies` before you debug anything else.
- **Most enrolment failures are scope, licensing, or a device that joined before the fix.**
  Enrolment is evaluated at join time; correcting the tenant does not repair devices that already
  joined.
- **Read the tenant before changing it.** Ten minutes of Graph reads produced a one-line fix.
  Guessing would have produced a week of profile edits.

## About Autopilot registration

- **The hardware hash contains the serial.** Set the serial, then export, then import. Editing the
  serial afterwards silently invalidates the record.
- **"Profile status: Assigned" is the whole registration chain in one column.** Use it as the
  go/no-go before touching a VM.
- **Import is idempotent**, so "re-import and re-assign" is a safe repair.
- **Orphan records accumulate** with every rebuild; target by group tag and clean up.

## About the profile and the API

- **`@odata.type` *is* the deployment mode.** There is no `deploymentMode` property; each mode is a
  derived type.
- **When an action endpoint is 403, the child resource usually works.** `assign` → 403
  `FeatureNotEnabled`; `POST …/{id}/assignments` → 201.
- **Some tenants refuse `PATCH` on Autopilot profiles** (400 `ModelValidationFailure`). Profiles are
  versioned by replacement.
- **Assign to All devices, not to individual records.** The portal has no per-device assign button
  because the profile is the unit of assignment.

## About the VMs

- **Firmware is the only source of truth.** `showvminfo` over memory, notes and spreadsheets.
- **VirtualBox locks the machine for 6–8 seconds after power-off.** Scripted `VBoxManage` sequences
  need that wait.
- **A vTPM is not a TPM.** Without an endorsement-key certificate, Windows reports
  `EkCertIsAvailable: false` / `Cannot be attested` and self-deploying mode is impossible
  (step 10). One `grep -i tpm` would have told me that on day one.
- **Never upgrade-install Windows on a machine that has been registered.** Clean install, new
  serial, new hash.

## About the enrolment itself

- **User-driven means the human signs in once** — password plus MFA. That is not a gap in the
  automation; it is the security model. Building around it (storing a password, scripting MFA)
  would break the thing the feature exists for.
- **The Autopilot page is the earliest proof.** *"Let's set things up for your work or school"*
  answers "did registration work?" two minutes into OOBE, before any device exists in Intune.
- **Keyboard injection replaces guest tools during OOBE**, because a fresh install has no local
  account. Send scan codes, verify each field, and never power-cycle mid-OOBE.
- **An empty field looks like a stuck VM.** Read the screen instead of waiting for a change.

## About verification

- **Three layers, three truths:** Windows, Entra, Intune. `AzureAdJoined: YES` with an empty
  `MdmUrl` and `AzureAdPrt: NO` is the fingerprint of joined-but-not-enrolled.
- **`isManaged: null` + `mdmAppId: null` in `GET /v1.0/devices`** is the same fingerprint from the
  tenant side.
- **Automate the check, not the clicking.** Graph answers in seconds what the portal refreshes in
  minutes — `scripts/Test-IntuneAutopilotState.ps1` exists for that reason.
- **Intermittent 500s are not evidence.** Re-issue the query before believing a failure.

## About the work itself

- **Verify each step before starting the next.** The chain is long — scope → serial → hash → profile
  → assignment → OOBE — and every link fails silently on its own.
- **Keep the failures in the documentation.** The self-deploying dead end cost more time than
  everything that worked, and it is the part a future reader will most likely repeat.
- **State what is proven and what is pending.** At the time of writing, the tenant is configured and
  three VMs are registered and assigned; the device count in Intune is 0 until one person signs in
  on each VM. Saying so is more useful than implying the lab finished itself.

## What I would do differently

1. Check for a TPM before designing around self-deploying mode (saves the largest detour).
2. Set serials on all VMs *before* the first hash export (saves a re-import per VM).
3. Write `Test-IntuneAutopilotState.ps1` on day one instead of clicking through the portal.
4. Script the OOBE keystrokes earlier, with a verification read after every chunk.

## What comes next, if the lab continues

- Complete the three sign-ins, then capture *Devices → All devices* for the repository.
- Add one compliance policy and one Win32 app, and prove they land on the device after enrolment.
- Add an ESP (Enrollment Status Page) configuration so the employee sees what is being set up.
- Try a device group + dynamic group tag instead of *All devices*, closer to production practice.
