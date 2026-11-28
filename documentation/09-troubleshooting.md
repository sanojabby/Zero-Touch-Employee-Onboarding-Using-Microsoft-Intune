# Step 9 — Troubleshooting: "the device never appeared in Intune"

![The Autopilot record with enrollment status Unknown](../screenshots/autopilot-record-not-assigned.png)

*The state this page diagnoses: the record exists, the device never enrolled.*

Work down this list and **stop at the first case that matches**. Each case names the layer that is
broken, so the fix is in one place instead of everywhere.

## Case 1: The sign-in never finished

**Symptom:** `dsregcmd /status` shows `AzureAdJoined: NO`, or the VM is still sitting at the account
prompt. Nothing exists in Entra.
**Cause:** the password/MFA step was not completed, or the VM was reset mid-OOBE.
**Fix:** finish the sign-in. Confirm the account is a member of the tenant and licensed before
trying again.

## Case 2: The device is in Entra, is managed by another MDM, or was signed in personally

**Symptom:** `GET /v1.0/devices` returns the object with `mdmAppId` set to something other than
`0000000a-0000-0000-0000-000000000000`, or `isManaged: false` with a *personal* registration.
**Cause:** at OOBE someone chose *Sign in with Microsoft* (a personal account) or the tenant has a
different MDM authority registered.
**Fix:** remove the Entra object, reinstall clean, and use *Set up for work or school*.

## Case 3: joined in Entra but missing from Intune

**Symptom:** the device exists in Entra, `mdmAppId: null`, `isManaged: null`, and
`managedDevices` does not list it. This is exactly what `win11-01` shows in step 8.
**Cause:** the join worked, the automatic MDM enrolment did not.
**Fix, in this order:**

1. **MDM user scope** — must be `all` or a group containing the user (step 3). `none` breaks every
   new device silently.
2. **MDM authority** — `verifyWindowsEnrollmentAutoDiscovery` must return `true`.
3. **Licensing** — the user's licence must include the Intune service plan.
4. **Device limit** — 5 per user by default; a 6th device is refused.
5. **Force one attempt** from an elevated prompt, then sync:

   ```cmd
   deviceenroller.exe /c /AutoEnrollMDM
   ```

   Then *Settings → Accounts → Access work or school → Info → Sync*.
6. If it still fails, read the logs: `%ProgramData%\Microsoft\Enrollment\*` and
   *Event Viewer → Applications and Services Logs → Microsoft → Windows →
   DeviceManagement-Enterprise-Diagnostics-Provider*.

Scope and licence changes are **not retroactive**: a device that joined before the fix needs
step 5 above, or a re-join.

## Case 4: Autopilot never triggered during OOBE

**Symptom:** the VM shows a consumer setup ("Let's connect you to a network", "Let's add your
Microsoft account") instead of *"Let's set things up for your work or school"*.
**Cause:** the hardware hash did not match a record, or the record has no profile.
**Fix:**

- re-read the serial in firmware (`VBoxManage showvminfo`) and compare it with the Autopilot record
  — the serial is inside the hash, so a changed serial invalidates it;
- check **Profile status** in *Windows Autopilot devices*: empty means no assignment (step 5);
- re-export the hash and re-import if the firmware changed (it is idempotent — no duplicates).

## Case 5: Self-deploying profile fails at "Securing your hardware"

**Symptom:** `0x800705b4`, then `0x801c03ea`.
**Cause:** TPM attestation failed. A VM without an attestable TPM 2.0 (endorsement-key
certificate) cannot do this, ever. Full analysis: [step 10](10-self-deploying-mode.md).
**Fix:** use user-driven mode on this hardware.

## Case 6: Enrolled, but the name / policies are wrong

**Symptom:** the device enrolled as `DESKTOP-XXXXX`, or assigned apps never arrive.
**Cause:** the profile was not the one assigned, or the device picked up an assignment meant for a
different group.
**Fix:** `GET /beta/deviceManagement/windowsAutopilotDeploymentProfiles/{id}` → check
`deviceNameTemplate`. Then Intune → the device → *Sync*. Remember this tenant rejects profile
`PATCH`; replace the profile instead.

## Case 7: Everything looks right, nothing appears

**Symptom:** the join completed minutes ago; Graph and the portal both show nothing.
**Cause:** replication lag. Entra and Intune converge in seconds to minutes; the portal view can lag
up to ~15 minutes.
**Fix:** wait, then re-read Graph. Give a fresh enrolment 15 minutes before escalating.

## Case 8: The VM console will not take input

**Symptom:** `VBoxManage modifyvm` fails with *machine is already locked for a session*;
`guestcontrol` says access denied; `keyboardputstring` types `ello` instead of `hello`.
**Cause:** VirtualBox session lock after power-off; no local account in the guest during OOBE;
character loss on a busy console.
**Fix:** power off, wait 6–8 s, retry. Use `keyboardputscancode` for keys (Enter `1c 9c`, Esc
`01 81`, Tab `0f 8f`) and send text in short chunks, verifying each field on screen.

## Lessons learned

- **Order the checks by layer, not by likelihood.** "Is it in Entra?" before "is it in Intune?" turns
  a vague symptom into one broken layer in under a minute.
- **Most "Autopilot is broken" reports are enrolment-scope problems.** Autopilot registration and
  MDM auto-enrolment are separate pipelines; the second one is off by default and fails silently.
- **Non-retroactive settings are the trap.** Everything about enrolment is evaluated at join time,
  so fixing the tenant never fixes the device that already joined. Forcing a new attempt is part of
  the fix, not an optional extra.
- **Time-box replication before debugging.** Fifteen minutes of waiting looks like fifteen minutes
  wasted until you spend an hour proving there was nothing wrong.
- **Write the error codes down when they appear.** `0x800705b4` / `0x801c03ea` only make sense in
  context; captured at the moment they happen they save a future hour.
