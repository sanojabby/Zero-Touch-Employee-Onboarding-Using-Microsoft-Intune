# Step 1 — The problem zero-touch onboarding solves

![The Windows Autopilot devices list in the Intune admin center, with 0 items loaded](../screenshots/autopilot-devices-empty.png)

*The starting point: the Autopilot list is empty, because no machine has been registered yet.*

## The old way, on a real desk

A new employee starts on Monday. On Friday a laptop arrives in a store room. Someone in IT
unboxes it, images it, names it by hand, joins it to the domain, installs the standard software,
labels it, and writes the serial in a spreadsheet. On Monday the employee waits at the service desk
while somebody repeats half of that because the machine was imaged three weeks earlier and the
policies have moved on.

The cost is not the hour of work. The cost is the variance: every machine is built slightly
differently, by whoever was free that day, and the differences only show up months later as
"this laptop behaves differently from that one".

## What zero-touch changes

| Manual step | Zero-touch replacement |
| --- | --- |
| Type the computer name | `deviceNameTemplate` builds it from the serial: `%SERIAL%` |
| Join the domain / Entra | Autopilot joins Entra ID during OOBE, using the employee's own account |
| Enrol in Intune | Automatic MDM enrolment fires right after the join |
| Install the standard apps | Intune pushes them on first check-in |
| Record the serial | The hardware hash was registered at purchase time |
| Hand over credentials | The employee signs in once, themselves |

The technician's job moves from *building machines* to *registering hardware and shaping policy*.
The build is identical every time because it is the same profile, not the same person.

## Where this lab sits

This repository rebuilds the flow with three VirtualBox VMs instead of purchased laptops, because
a VM can be wiped and reinstalled a dozen times in an afternoon while a laptop cannot. Everything
except the firmware behaves the same as real hardware — and the firmware is exactly where the lab
hits its one hard wall (step 10: no TPM means no self-deploying mode).

## Lessons learned

- **The first thing to automate is naming, not software.** Half of the manual work is
  bookkeeping — names, serials, ownership. Autopilot removes that before the employee sees the
  device, and it is the cheapest part to get right.
- **Zero-touch does not mean zero-sign-in.** In user-driven mode the employee authenticates once.
  That single interaction is what makes the device *theirs*, and it is also the only step that
  cannot be scripted — worth deciding early whether that is acceptable or whether you need
  self-deploying mode (shared/kiosk devices, and in this lab: impossible, see step 10).
- **A lab on VMs is a legitimate rehearsal.** The tenant-side steps are identical to production;
  only the hardware registration source changes.
