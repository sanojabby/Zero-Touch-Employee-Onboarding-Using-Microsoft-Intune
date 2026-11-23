# Step 3 — Turning on enrolment (MDM user scope)

![Autopilot devices page with one record: profile not assigned, enrollment status unknown](../screenshots/autopilot-record-not-assigned.png)

*A record exists, but Profile status is Not assigned and enrollment is Unknown. Automatic enrolment is one of the two switches that has to be on before that column can ever change.*

This step is one property, and without it nothing else in the lab matters.

The screenshot above is the *Devices | Enrollment* hub — the page where the two enrolment controls
in this step live: **Automatic Enrollment** (MDM user scope) and **Device limit restriction**.

## The change

The mobility policy `0000000a-0000-0000-0000-000000000000` came back with `appliesTo: "none"`,
which means: users may use Intune, but their Windows devices will never enrol automatically.

```http
PATCH https://graph.microsoft.com/beta/policies/mobileDeviceManagementPolicies/0000000a-0000-0000-0000-000000000000
Content-Type: application/json

{ "appliesTo": "all" }
```

In the portal this is *Devices → Enrollment → Automatic Enrollment → MDM user scope: All*.

## Proving it took

Re-read the same object. The only thing that should have changed is the value:

```
appliesTo: "none"  →  "all"
```

Then re-check the two conditions that have to be true together:

| Check | Expected | If wrong |
| --- | --- | --- |
| `verifyWindowsEnrollmentAutoDiscovery` | `true` | the domain is not verified, or the tenant is not licensed for Intune |
| MDM user scope | `all` (or a group containing the lab user) | joins will succeed and enrolments silently will not |
| MFA at join | `notRequired` by policy in this lab | a tenant with security defaults may still prompt for MFA at sign-in — that is expected, not a failure |

Scope propagation to new devices takes a few minutes. A device that joined *before* the change does
not retroactively enrol; it needs `deviceenroller.exe /c /AutoEnrollMDM` or a re-join (step 8).

## Lessons learned

- **`appliesTo: "none"` is the default in a new tenant, and it fails silently.** Nothing errors:
  the user signs in, Windows says the device is joined, and Intune stays empty. Always check this
  switch *before* debugging Autopilot.
- **One property, two systems.** The scope lives in a policy object, but its effect appears in
  Entra (`mdmAppId` on the device) and in Intune (`managedDevices`). Verifying only one of the two
  leaves half the chain unproven.
- **Scope changes are not retroactive.** Devices joined earlier keep their unmanaged state until
  something forces a new enrolment attempt. Plan the order: scope first, install second.
- **Groups beat "All" in production.** `all` is fine for a three-VM lab; in a real tenant a pilot
  group keeps a mistake from enrolling the whole company at once.
