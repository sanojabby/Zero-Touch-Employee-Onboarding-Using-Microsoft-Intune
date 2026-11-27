# Step 7 — OOBE and enrolment: what the employee sees, and where automation stops

![Windows 11 out-of-box experience showing Let's set things up for your work or school](../screenshots/autopilot-oobe-work-or-school.png)

*Captured on win11-02: no region screen and no consumer account, just the work or school sign-in.*

This is the moment the whole lab exists for. A freshly installed Windows 11 boots, and instead of a
consumer setup it says:

> **Let's set things up for your work or school.**

That single sentence is the proof that the hardware hash matched an Autopilot record **and** that a
deployment profile is assigned to it. If you see *"Let's connect you to a network"* or *"Let's add
your Microsoft account"* instead, stop — Autopilot did not trigger, and the problem is in step 4 or 5,
not here.

## The sequence

| # | Screen | What happens behind it | What a human must do |
| --- | --- | --- | --- |
| 1 | *Let's set things up for your work or school* | the device was recognised from its hash | type the UPN — e.g. `labuser@contoso…onmicrosoft.com` |
| 2 | *Enter your password* | device authentication begins | **the password, and the MFA code** |
| 3 | *Setting up for your organization* (ESP) | Entra join, then MDM auto-enrolment, then policy | nothing; the VM may reboot once |
| 4 | Desktop | device named after its serial, user a local admin (this profile) | nothing |

Steps 1 and 3–4 are automatic. Step 2 is the whole design: in **user-driven** Autopilot the employee
authenticates themselves, so the device is bound to a real person and gets a Primary Refresh Token.

## The hand-off, stated plainly

I did not type the lab user's password, and the workflow was built so that I never need to. The run
stopped at the password page and a person completed it. Anything else — storing a password to
automate a tenant sign-in, or scripting an MFA prompt — would defeat the security model the whole
feature exists to support.

Consequences worth expecting:

- **Every VM needs its own hand-off.** Three VMs, three sign-ins. Cloning a VM after enrolment does
  not clone the enrolment; it produces a duplicate device identity that Intune will refuse.
- **If a passkey / FIDO prompt appears**, press `Esc`, then `Tab`, then `Enter` to fall back to the
  password. Windows 11 25H2 prefers passkeys on some builds.
- **The account must be a member of the tenant and licensed for Intune**, otherwise OOBE fails with
  a generic *"Something went wrong"* after the password.

## Working the VM console without guest tools

A freshly installed OOBE device has **no local account**, so `VBoxManage guestcontrol` cannot run
anything in it. The only automation surface is the virtual keyboard, which sends PS/2 scan codes:

| Key | Scan code | Key | Scan code |
| --- | --- | --- | --- |
| Enter | `1c 9c` | Esc | `01 81` |
| Tab | `0f 8f` | Ctrl+A | `1d 1e 9e 9d` |
| Delete | `e0 53 e0 d3` | Shift | `2a aa` |
| Down arrow | `e0 50` | letter `x` | `2d ad` |

```bash
VBoxManage controlvm "win11-02" keyboardputscancode 1c 9c     # press Enter
```

Rules that kept this reliable:

1. **Send text in short chunks** — `keyboardputstring` drops leading characters on a busy console.
2. **Verify each field on screen before sending the next key.** I proved the channel worked by
   injecting a single `x` into the email field, confirming it appeared, then clearing the field with
   `Ctrl+A` / `Delete` before handing the VM over.
3. **Never power-cycle during OOBE.** A reset restarts OOBE from the beginning, which costs the whole
   sign-in again.

## What was observed in this lab

| VM | Screen reached | State |
| --- | --- | --- |
| `win11-02` | *Let's set things up for your work or school*, email field empty | waiting for the account name — no Entra object exists yet for `SANO-VM-002` |
| `win11-03` | same flow, at the password page | waiting for the password |
| `win11-01` | lock screen — installed before the tenant was prepared | `AzureAdJoined: YES`, `MdmUrl` empty, `AzureAdPrt: NO` → joined, never enrolled (see step 9, case 3) |

`win11-01` is the useful counter-example: it proves that reaching Windows is not the same as being
managed, and it shows what a join without enrolment looks like from inside.

## Lessons learned

- **The Autopilot page is the diagnostic, not the desktop.** *"Let's set things up for your work or
  school"* is a yes/no answer to "did the registration half of the chain work?" — available two
  minutes into OOBE, long before any device appears in Intune.
- **Design the workflow around the credential, not around it being annoying.** The password prompt
  is not an obstacle to automate away; it is the boundary between IT's automation and the
  employee's identity. Self-deploying mode exists for the cases where that boundary is wrong, and
  step 10 shows why it cannot be faked on a VM.
- **Keyboard injection is a last resort, and it must be verified.** Scan codes work, but they are
  blind: without checking the screen after each chunk I would not have known whether the field had
  the right text. One `x` in, read it, clear it — that is the test.
- **An empty field can look like a stuck VM.** OOBE waiting at the email prompt renders identically
  to OOBE that has given up. Read the screen, not the pause.
- **Do not clone after enrolment.** Duplicate hardware identity is rejected or duplicated in the
  tenant; rebuild the VM and give it a new serial instead.
