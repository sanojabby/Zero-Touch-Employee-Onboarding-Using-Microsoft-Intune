# Step 5 — The deployment profile, and its assignment

![Windows Autopilot devices with four serials, Profile status Assigned, VirtualBox details below](../screenshots/autopilot-devices-and-vm-hardware.webp)

*The result of the assignment: every record shows Profile status Assigned.*

A registered device knows *that* it is an Autopilot device. The profile decides *what OOBE does*:
does it join Entra or AD, is the user a standard user or a local admin, what is the machine called,
does it ask for a language screen.

## The profile used in this lab

| Setting | Value | Why |
| --- | --- | --- |
| Name | `SANO Lab User Driven Entra join` | one profile per purpose, named so the purpose is obvious |
| Deployment mode | **User-driven** | the employee signs in; the only mode that works without a TPM here |
| Join type | **Microsoft Entra join** | no on-premises domain in this lab |
| Device name template | `%SERIAL%` | `SANO-VM-002` in Intune matches the sticker on the box |
| User account type | **Administrator** | lab convenience; production would use Standard User |
| Pre-provisioning (WhiteGlove) | **off** | needs a technician hand-off, defeats the point |
| Language / keyboard | not set | Windows defaults; set them when the workforce is not English |

Created through Graph:

```http
POST https://graph.microsoft.com/beta/deviceManagement/windowsAutopilotDeploymentProfiles
Content-Type: application/json

{
  "@odata.type": "#microsoft.graph.azureADWindowsAutopilotDeploymentProfile",
  "displayName": "SANO Lab User Driven Entra join",
  "description": "lab",
  "deviceNameTemplate": "%SERIAL%",
  "deviceType": "windowsPc",
  "locale": "en-US",
  "preprovisioningAllowed": false,
  "extractHardwareHash": false,
  "hardwareHashExtractionEnabled": false,
  "outOfBoxExperienceSetting": { "userType": "administrator" }
}
```

Result: id `42be4683-dadb-4b62-a336-c122e185c8f9`.

## Assignment — through the child resource, not the action

The obvious call, `POST …/windowsAutopilotDeploymentProfiles/{id}/assign`, returns
**403 `FeatureNotEnabled`** on this tenant. There is also no `unassign` action. The reliable path is
the child collection:

```http
POST https://graph.microsoft.com/beta/deviceManagement/windowsAutopilotDeploymentProfiles/42be4683-…/assignments
Content-Type: application/json

{
  "target": { "@odata.type": "#microsoft.graph.allDevicesAssignmentTarget" }
}
```

HTTP 201. Read it back: `source: "direct"`, target `allDevicesAssignmentTarget`, `filter: none`.
The portal shows the same thing as *Assigned to: All devices* on the profile's properties.

**Assign the profile, never individual devices.** Because the target is *All devices*, every
Autopilot record — including the orphan `SANO-VM-001` — inherits it. The portal has no per-record
assign button for this reason; the device list is for registration only.

## Quirks that cost time

| Symptom | Cause | Fix |
| --- | --- | --- |
| `PATCH` on the profile → 400 `ModelValidationFailure` | this tenant rejects updates to Autopilot profiles | build a replacement profile, assign it, then remove the old assignment and delete the old profile |
| `assign` action → 403 `FeatureNotEnabled` | the action is gated on this tenant | use `POST …/{id}/assignments` (201) |
| long `description` → 400 | length/validation limit | keep it short (`lab`) |
| `deploymentMode` in the body → 400 *Could not find a property* | it is not a Graph property on this type | the mode is implied by `@odata.type` (`azureADWindowsAutopilotDeploymentProfile` = user-driven Entra join) |

## Lessons learned

- **The `@odata.type` *is* the deployment mode.** I spent time looking for a `deploymentMode`
  field because that is what the portal calls it. Graph models each mode as a separate derived type:
  `azureADWindowsAutopilotDeploymentProfile` (user-driven), `azureADSelfDeploying…`,
  `azureADPreProvisioning…`. Read the type, not a field.
- **When an action endpoint is forbidden, look for the child resource.** `assign` was 403 while
  `assignments` was 201 — same effect, different surface. The portal uses the child resource too.
- **An immutable profile is a design constraint, not a bug.** This tenant refuses `PATCH`, so the
  profile is versioned by *replacement*. Worth knowing before you plan a policy change window.
- **Assign broadly, filter later.** *All devices* plus a group tag is far less work than maintaining
  per-device assignment, and it survives rebuilds of the lab.
