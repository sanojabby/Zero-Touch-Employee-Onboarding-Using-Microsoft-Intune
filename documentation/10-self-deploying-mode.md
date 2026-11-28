# Step 10 — Why self-deploying mode cannot work on these VMs

![The same photo: VirtualBox details show no TPM device](../screenshots/autopilot-devices-and-vm-hardware.webp)

*No TPM device is configured, so there is no endorsement key to attest with.*

Self-deploying mode is the variant that enrols a device **with no user sign-in at all** — the
dream version of zero-touch: ship the laptop, it provisions itself, the user finds it ready. It was
the first thing I tried, because it would have removed the only manual step in this lab.

It cannot work here, and the reason is hardware, not configuration.

## What self-deploying mode requires

1. **TPM 2.0 with a working endorsement key (EK) and an EK certificate**, so Windows can perform
   **TPM attestation** and prove to the service that this is genuine hardware.
2. **Secure Boot enabled**, so the measurement chain being attested is trustworthy.
3. A **self-deploying** deployment profile (`azureADSelfDeployingWindowsAutopilotDeploymentProfile`),
   assigned to a **device group** (the mechanism needs no user), with the user-driven profile
   unassigned — one device cannot have two Autopilot behaviours.

## What these VMs have

`VBoxManage showvminfo` on all three VMs (VirtualBox 7.2.14 r174565):

| Property | Value | Consequence |
| --- | --- | --- |
| `Firmware` | `EFI` | fine — but not the same as Secure Boot |
| `Chipset` | `piix3` | legacy chipset; no TPM device attached |
| `SecureBoot` | `off` | attestation chain not trusted |
| `tpmtype` | **absent** | **no TPM at all** — not even an emulated one |

VirtualBox 7.x *can* attach an emulated TPM 2.0 (`--tpm-type=2.0`), so the obvious next question is
"why not just add one?" Because an emulated TPM has **no endorsement-key certificate**: Windows
reports `EkCertIsAvailable: false` and the attestation result is `Cannot be attested`
(VirtualBox issue [#497](https://github.com/VirtualBox/virtualbox/issues/497)). Microsoft's own
guidance says self-deploying mode needs TPM attestation and does not work in virtual machines,
vTPM or not.

## What the attempt actually did

| Stage | Result |
| --- | --- |
| Profile created and assigned | fine — the Autopilot machinery works |
| OOBE starts, *Securing your hardware* | stops, error **`0x800705b4`** (timeout) |
| Retry / continue | fails with **`0x801c03ea`** — attestation failed, so no device token exists to join with |

Without a device token there is no Entra object, no Intune enrolment, and nothing to troubleshoot
inside Windows. The failure is upstream of everything in step 9.

## What a real attempt would need

- a physical machine or a hypervisor with **TPM 2.0 passthrough including the EK certificate**
  (Hyper-V with a vTPM on supported hardware is the usual path), and Secure Boot on;
- a **new self-deploying profile**, with the user-driven profile unassigned first — and on this
  tenant profiles cannot be `PATCH`ed (400 `ModelValidationFailure`), so that means replacing the
  profile and its assignments;
- assignment to a **device group** rather than *All devices*;
- a **fresh OOBE per VM** — there is no WinRE reset path here, so a clean install each time.

## Decision

Self-deploying mode is **closed** for this lab. User-driven mode (step 7) is the correct choice for
this hardware, and the single sign-in it requires is also the right security behaviour for
employee-owned devices.

## Lessons learned

- **"It should work" is a hypothesis, not a finding.** Microsoft's limitation is one sentence in the
  docs and one line in `showvminfo`. Reading both first would have skipped the whole experiment.
- **A vTPM is not a TPM.** The presence of the device is not the presence of an identity: without an
  EK certificate there is nothing to attest, and Windows says so in plain words
  (`Cannot be attested`) if you know where to look.
- **Attestation failures are upstream of everything you know how to debug.** No token means no
  device object, so no `dsregcmd` output, no enrolment logs, no Intune record. Recognising that
  boundary saved hours of looking for evidence that could not exist.
- **The error code names the layer.** `0x800705b4` is a timeout at *Securing your hardware*;
  `0x801c03ea` is the attestation failure that follows it. Two codes, one cause.
- **Design for the hardware you have.** The "zero-touch, zero-sign-in" version of this project needs
  hardware I do not own; the honest outcome is user-driven mode with one human step, documented
  rather than hidden.
