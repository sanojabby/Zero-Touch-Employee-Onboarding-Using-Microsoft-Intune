# Documentation index

One file per stage of the build, in the order the work actually happened. Every step ends with a
**Lessons learned** section — what surprised me, what I would do differently, and what the step
cost me in time.

| # | Step | What it answers | State |
| --- | --- | --- | --- |
| 0 | [Original project brief](00-project-brief.md) | The first version of the README, kept for context | — |
| 1 | [The problem](01-the-problem.md) | Why zero-touch exists and what it replaces | — |
| 2 | [Tenant assessment](02-tenant-assessment.md) | How to read a tenant before changing anything | done |
| 3 | [Enrolment prerequisites](03-enrolment-prerequisites.md) | MDM authority, MDM user scope, licensing | done |
| 4 | [Autopilot registration](04-autopilot-registration.md) | Getting a VM's hardware hash into Intune | done |
| 5 | [Deployment profile](05-deployment-profile.md) | The profile, its assignment, and its API quirks | done |
| 6 | [VM preparation](06-virtualbox-preparation.md) | Firmware, serial, boot order, Windows edition | done |
| 7 | [OOBE and enrolment](07-oobe-and-enrolment.md) | What the employee sees, and where automation stops | open — needs a sign-in |
| 8 | [Verification](08-verification.md) | Proving the device is managed, three ways | waiting on step 7 |
| 9 | [Troubleshooting](09-troubleshooting.md) | Decision tree for "the device never appeared" | reference |
| 10 | [Self-deploying mode](10-self-deploying-mode.md) | Why the no-sign-in variant cannot work in a VM | closed — ruled out |
| 11 | [Lessons learned](11-lessons-learned.md) | The whole lab condensed | — |

## Continuing this lab

The tenant side is finished. The devices are registered, the profile is assigned, and the OOBE
already proves it by showing the Autopilot page instead of a consumer setup. What is missing is one
human sign-in per VM.

**Checklist to finish:**

1. Boot `win11-02`, wait for *"Let's set things up for your work or school"*.
2. Type the lab user's UPN, then enter the password and the MFA code by hand at the VM console.
   If a passkey prompt appears, press `Esc` → `Tab` → `Enter` to fall back to password.
3. Wait for *Setting up for your organization* to finish. Do not power off during OOBE.
4. Repeat for `win11-03`, then `win11-01` (it is already Entra-joined; see step 8, case 3).
5. Run the check:

   ```powershell
   ./scripts/Test-IntuneAutopilotState.ps1
   ```

6. Expected change: `enrollmentState` goes `notContacted` → `enrolled`, `managedDevices` returns
   3 devices, and `screenshots/` gains a capture of **Devices → All devices** with three rows.
7. Fill the result into [step 8](08-verification.md) under *Observed after sign-in*.

If a device joins but does not enrol, do not start from the top — jump to
[Troubleshooting case 3](09-troubleshooting.md#case-3-joined-in-entra-but-missing-from-intune).
