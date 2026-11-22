# Step 2 — Assessing the tenant before touching it

![Creating a user in the Microsoft Entra admin center, with groups and licences assigned](../screenshots/entra-create-user.png)

*Users, groups and licences in the tenant - what I read before changing any device setting.*

Before changing anything, I read the tenant the way an engineer joining a new customer would:
what is the authority, who is licensed, what already exists, and what is silently switched off.
Every answer below came from Microsoft Graph, not from memory of the portal.

```powershell
Connect-MgGraph -Scopes 'DeviceManagementManagedDevices.Read.All','Device.Read.All',
                         'DeviceManagementServiceConfig.Read.All','Organization.Read.All'
```

## What I asked, and what came back

| Question | Query | Answer in this tenant |
| --- | --- | --- |
| Who am I, in which tenant? | `GET /v1.0/organization` | `contosocloudlab.onmicrosoft.com`, id `8d6c3380-7cee-4409-a010-0603dcfa0540` |
| Is this tenant even Intune-ready? | `verifyWindowsEnrollmentAutoDiscovery(domainName='contosocloudlab.onmicrosoft.com')` | `true` on both `/v1.0` and `/beta` |
| Is an MDM authority set? | Intune service principal `0000000a-0000-0000-0000-000000000000` | present and enabled; no Configuration Manager co-management objects |
| Will Windows devices auto-enrol? | `GET /beta/policies/mobileDeviceManagementPolicies/0000000a-…` | `appliesTo: "none"` ← **the blocker, see step 3** |
| Is anyone licensed? | `GET /v1.0/users/{id}/licenseDetails` | the lab user holds a licence whose service plans include Intune |
| What is already enrolled? | `GET /v1.0/deviceManagement/managedDevices` | **0 devices** |
| What exists in Entra? | `GET /v1.0/devices` | `win11-01`, `sano`, `SANO-VM-001/003/004` — all with `isManaged: null`, `mdmAppId: null` |
| Any enrolment restrictions? | `GET /beta/deviceManagement/deviceEnrollmentConfigurations` | platform restriction: nothing blocked, no min/max OS version |
| How many devices may a user enrol? | device limit restriction | 5 per user (tenant default), 0 used |
| Conditional Access, compliance, terms? | respective endpoints | 0 / 0 / 0 — nothing to fight with |

`verifyWindowsEnrollmentAutoDiscovery` returning `true` is the single most useful check here: it
proves the domain resolves to a tenant that accepts Windows enrolment. A `false` there means no
amount of profile work will help.

## Reading the result correctly

Two lines in that table are easy to misread:

- `verifyWindowsEnrollmentAutoDiscovery: true` says *this tenant can accept enrolments*. It says
  nothing about whether they will happen automatically. That is MDM user scope, and it was `none`.
- Five objects in `GET /v1.0/devices` with `mdmAppId: null` means those machines are known to
  Entra but are not managed by any MDM. They were added by hand or by a personal sign-in. That is
  the exact signature of "joined, never enrolled", and it is what step 8 looks for.

## Lessons learned

- **MDM authority and MDM user scope are two different switches.** The authority decides *who owns
  device management in the tenant*; the scope decides *which users' devices enrol automatically*.
  A tenant can pass every "is Intune enabled" check and still enrol nothing, because the scope is
  `none` — which is precisely the default in a fresh developer tenant.
- **`isManaged: null` + `mdmAppId: null` is a fingerprint, not noise.** Learning to read it saved me
  from blaming Autopilot later, when the real cause was a device that had never enrolled.
- **Read before you write.** The assessment took ten minutes and produced the exact list of things
  to change (one thing: the scope). Guessing would have produced a week of profile edits.
- **Beta endpoints are unavoidable.** `mobileDeviceManagementPolicies` and
  `windowsAutopilotDeviceIdentities` do not exist on `/v1.0`; plan for the beta surface from day one.
