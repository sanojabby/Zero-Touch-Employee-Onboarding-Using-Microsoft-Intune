# Zero-Touch Employee Onboarding with Microsoft Intune

**A clean Windows 11 machine turns itself into a named, Entra-joined, Intune-managed employee
device — with no technician sitting in front of it.**

This repository is the working record of that lab. It shows what the tenant needed before the
first machine could enrol, how three VirtualBox VMs were registered as Windows Autopilot devices,
what an employee actually sees during the out-of-box experience (OOBE), and how to prove afterwards
that the device really is managed. Where a step failed, the failure and its fix are written down
instead of being deleted.

Tenant: `contosocloudlab.onmicrosoft.com` (`8d6c3380-7cee-4409-a010-0603dcfa0540`)
Lab hardware: three VirtualBox VMs — `win11-01`, `win11-02`, `win11-03` — serials `SANO-VM-002/003/004`

---

## The idea in one paragraph

Zero-touch onboarding means the IT department never opens the box. The manufacturer ships the
laptop, its hardware fingerprint is already in Intune, a deployment profile is already assigned,
and the employee only types their work email and password. Everything else — the device name, the
Entra join, the Intune enrolment, the policies — happens by itself. This lab rebuilds that flow on
virtual machines, so the whole chain can be broken and repaired without buying hardware.

## Status at the time of writing

| Layer | State | Where |
| --- | --- | --- |
| MDM authority + automatic enrolment | configured and verified | [step 2](documentation/03-enrolment-prerequisites.md) |
| Autopilot hardware records | 4 imported, profile **Assigned** | [step 3](documentation/04-autopilot-registration.md) |
| Deployment profile | user-driven Entra join, `%SERIAL%` naming | [step 4](documentation/05-deployment-profile.md) |
| OOBE reaching the Autopilot page | observed on `win11-02` and `win11-03` | [step 6](documentation/07-oobe-and-enrolment.md) |
| Managed devices in Intune | **0 — waiting on one interactive sign-in per VM** | [step 7](documentation/08-verification.md) |

The last row is the honest part. Autopilot cannot sign in on the employee's behalf in user-driven
mode: the password and the MFA code belong to a human. Every click before that point is
automated, and everything after it is automated too — but that one hand-off is not, and this lab
does not pretend otherwise. [Step 6](documentation/07-oobe-and-enrolment.md) explains exactly where
the line is and why self-deploying mode (which would remove it) cannot work on a VM.

## The flow this repository documents

```
  1. Tenant ready          2. Device known           3. Profile assigned        4. Employee signs in
  ─────────────────        ─────────────────          ───────────────────        ────────────────────
  MDM scope = All     →    hardware hash in     →     user-driven Entra    →     email + password
  authority = Intune       Autopilot records          join, name=%SERIAL%        + MFA (once)
        │                        │                          │                          │
        └── without this         └── without this           └── without this           └── device joins,
            nothing enrols           OOBE is a plain           OOBE never says           enrols, and appears
                                     consumer setup            "work or school"          in Intune → Devices
```

## What is in here

| Path | What it holds |
| --- | --- |
| [`documentation/`](documentation/README.md) | The step-by-step build, one file per stage, each ending with **Lessons learned** |
| [`screenshots/`](screenshots/) | Evidence from the tenant, the VM host and the OOBE, one capture per step |
| [`scripts/Test-IntuneAutopilotState.ps1`](scripts/Test-IntuneAutopilotState.ps1) | One command that reports whether the VMs have contacted Autopilot yet |
| [`AutopilotHash.ps1`](AutopilotHash.ps1) | Collects the hardware hash a machine needs before it can be registered (step 4) |
| [`documentation/00-project-brief.md`](documentation/00-project-brief.md) | The original project brief this lab grew out of |

## Continue here

If you are picking this lab up later — or you are me, three weeks from now — start with
**[documentation/README.md](documentation/README.md)**. It lists the steps in order, says which ones
are finished, and gives the checklist for the one thing still outstanding: signing in on each VM so
the device count in Intune moves from 0 to 3.

## Reading order for someone new to Intune

1. [The business problem](documentation/01-the-problem.md) — what zero-touch replaces.
2. [Tenant assessment](documentation/02-tenant-assessment.md) — how to read a tenant before changing it.
3. Steps 2–4 — the three switches that make Autopilot possible.
4. [Step 6](documentation/07-oobe-and-enrolment.md) — what the employee sees.
5. [Step 7](documentation/08-verification.md) — prove it, from the portal, from Graph, from inside Windows.
6. [Lessons learned](documentation/11-lessons-learned.md) — the summary, if you only read one page.
