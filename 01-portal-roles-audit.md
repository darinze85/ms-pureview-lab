# 01 – Portal, roles and audit

**Status:** ✅ Closed, with one open failure: roles done; the unified audit log turned on at 14:43 UTC but **read `False` again at 16:35 UTC**, so no audit search has succeeded yet (see 8). Carried forward to Topic 10 (Audit investigations)
**Date:** 2026-12-04

## Concepts

### Purview role groups vs Entra roles

| | Microsoft Entra roles | Microsoft Purview role groups |
|---|---|---|
| Where managed | Entra admin center (or Purview → Settings → Roles and scopes → Microsoft Entra ID) | Purview → Settings → Roles and scopes → Role groups |
| Scope | Whole tenant, all Microsoft 365 services | Purview solutions only (audit, DLP, labels, eDiscovery…) |
| Granularity | Broad (Global Admin, Compliance Admin) | Fine-grained: a role group bundles individual roles, e.g. *Audit Reader* = just "View-Only Audit Logs" |
| Example | Compliance Administrator | Audit Reader, Content Explorer List Viewer, eDiscovery Manager |
| Least-privilege use | Avoid for day-to-day Purview tasks | Preferred: give people only the role group they need |

Entra roles such as Global Administrator and Compliance Administrator are **mapped** into Purview role groups automatically. That's why the admin account's *My permissions* tab shows role groups with "Mapped from Entra ID = Yes", even though I never added the account to them directly.

### Unified audit log
- Records user and admin activity across Exchange, SharePoint, OneDrive, Entra and Purview.
- Must be turned **on** (it usually is by default, but not always in a new trial tenant).
- Events show up after a delay: Microsoft says from about 60–90 minutes up to 24 hours, depending on the service.
- Audit (Standard) keeps records for 180 days. Audit (Premium), included with E5, keeps them for 1 year by default and adds more event types.

## Configuration

### 1. Reviewed built-in role groups
**Purview → Settings → Roles and scopes → Role groups**: there are 79 built-in role groups.

![Role groups list](screenshots/01-role-groups-list.jpg)

### 2. Least privilege for the test user
Added **daniel@blanny.us** to the **Audit Reader** role group. Its description is "Search, View, and Export Audit logs", and it contains a single role.
- Role groups → **Audit Reader** → **Edit** → **Add member → Choose users** → `daniel@blanny.us` → **Select** → **Done** → **Confirm**
- Member type: User · Admin units: Organization · Expiration: No expiry

![Audit Reader member](screenshots/01-audit-reader-member.jpg)

### 3. Checked how the admin account gets its access
**My permissions** tab for the lab admin: Data Catalog Curators, Data Estate Insights Readers, Organization Management and Purview Administrators, all **Mapped from Entra ID**. None of them were assigned directly in Purview.

![Admin permissions](screenshots/01-admin-my-permissions.jpg)

### 4. Turned on auditing
**Purview → Solutions → Audit → Search**
- The page showed: *"Sorry, we're having trouble figuring out if activity is being recorded. Try refreshing the page."* It also showed a **Start recording user and admin activity** button, and the search form was greyed out.
- A refresh didn't change anything.
- I clicked **Start recording user and admin activity**. Purview then asked to **Complete organizational setup** (the Exchange Online `Enable-OrganizationCustomization` step that a new tenant needs once), and I clicked **Yes**.
- After that, the button disappeared and the search form became usable.

![Audit status unknown](screenshots/01-audit-status-unknown.jpg)
![Org setup prompt](screenshots/01-audit-org-setup-prompt.jpg)

### 4b. Confirmed the real audit state in PowerShell
The portal still couldn't confirm the audit state, so I checked it from the Mac. Stable PowerShell 7.7.0 came from Homebrew's `powershell` **formula**, because the old `powershell` cask no longer exists. The Exchange Online module was `ExchangeOnlineManagement` 3.11.1.

```
pwsh ./scripts/check-audit-config.ps1
```

[`scripts/check-audit-config.ps1`](scripts/check-audit-config.ps1) is read-only. Result at 2026-12-04 13:06 UTC:

| Setting | Value | Meaning |
|---|---|---|
| UnifiedAuditLogIngestionEnabled | **False** | The unified audit log was **still off**, even though the portal button had disappeared |
| AdminAuditLogEnabled | True | Exchange admin audit logging is on |
| IsDehydrated | False | The organization setup *had* finished |
| AuditDisabled | False | Mailbox auditing by default is on |

So the portal's "Start recording" click finished the org setup but **did not** turn on audit ingestion. I tried to turn it on directly:

```
pwsh ./scripts/enable-audit.ps1
```

[`scripts/enable-audit.ps1`](scripts/enable-audit.ps1) runs `Set-AdminAuditLogConfig -UnifiedAuditLogIngestionEnabled $true` and reads the setting back. At 13:08 UTC it **failed**:

> `InvalidOperationInDehydratedContextException` … "The command you tried to run isn't currently allowed in your organization. To run this command, you first need to run the command: Enable-OrganizationCustomization."

That contradicts the `IsDehydrated : False` result from two minutes earlier. The setting read back as `False`. See Troubleshooting.

### 4c. Retried 40 minutes later, and found what the portal was hiding
At 13:48 UTC `enable-audit.ps1` failed with exactly the same error. Because the error tells you to run `Enable-OrganizationCustomization`, I ran that explicitly, then retried, with [`scripts/fix-dehydrated-audit.ps1`](scripts/fix-dehydrated-audit.ps1):

| Step (13:49 UTC) | Result |
|---|---|
| `Get-OrganizationConfig` → IsDehydrated | `False` |
| `Enable-OrganizationCustomization` | *"This operation is not required. Organization is already enabled for customization."* |
| `Set-AdminAuditLogConfig -UnifiedAuditLogIngestionEnabled $true` | Same `InvalidOperationInDehydratedContextException` |
| `UnifiedAuditLogIngestionEnabled` afterwards | `False` |

So the tenant is stuck: one command says organization customization is done, and the audit command says it isn't.

Then I clicked **Start recording user and admin activity** in the portal again, this time with the browser's network log open:

| Portal call | HTTP result | Response |
|---|---|---|
| `GET /api/adminauditlogconfig` | 200 | `UnifiedAuditLogIngestionEnabled: false` |
| `PATCH /api/adminauditlogconfig/EnableUnifiedAuditLogIngestion` (the Start recording button) | **500** | The same `InvalidOperationInDehydratedContextException` |
| `PATCH /api/OrganizationCustomization/Enable` (**Complete organizational setup → Yes**) | **500** | *"Organization is already enabled for customization."* |

**Both calls failed, but the portal showed no error.** It removed the Start recording button and enabled the search form as if it had worked. That explains what I saw the first time.

### 4d. Fourth attempt worked
At 14:27 UTC, while working on Topic 4, I ran [`scripts/fix-dehydrated-audit.ps1`](scripts/fix-dehydrated-audit.ps1) again. This time:

| Step | Result |
|---|---|
| `Enable-OrganizationCustomization` | Same "already enabled" message as before |
| `Set-AdminAuditLogConfig -UnifiedAuditLogIngestionEnabled $true` | **Ran OK**, with the warning that the change *"could take up to 60 minutes to take effect"* |
| `UnifiedAuditLogIngestionEnabled` straight afterwards | `False` |
| Same check at 14:43 UTC ([`scripts/check-topic4.ps1`](scripts/check-topic4.ps1)) | **`True`** |

Nothing changed between the failed attempts and this one except time (about 1 hour 20 minutes after the first attempt). So the "dehydrated" error looks like a backend state that cleared by itself, but I can't confirm that.

Even with Exchange reporting `True`, other parts of Purview hadn't caught up yet. At 14:45 UTC the Audit page still showed *"having trouble figuring out if activity is being recorded"*, and the auto-labeling policy in Topic 4 was still refused with `UnifiedAuditLogDisabledException`.

### 5. First audit search
A search named `T01-first-audit-search` (2026-12-03 00:00 to 2026-12-04 23:30 UTC, no filters) **failed** with *"Error with the inputs provided … check if the IPAddress, Site ID are valid and Search Duration is less than 6 months."* See Troubleshooting.

### 6. Sample data
I created made-up sample files in [`sample-data/`](sample-data/), each as `.docx` and `.txt`. They're used from Topic 2 onward.

| File | Contents | Used for |
|---|---|---|
| Fake-Payment-Cards | 5 fake card numbers that pass a Luhn check, plus keywords | Credit card SIT, DLP (Topics 2, 5, 6) |
| Fake-Employee-SSNs | 5 fake US SSNs with made-up names | SSN SIT, auto-labeling (Topics 2, 4) |
| Fake-Employee-Directory | 6 made-up staff with `EMP-######` employee IDs | Custom SIT (Topic 2) |
| Control-EMP-Bin-Labels (.txt) | `EMP-######`-shaped bin labels with no employee keywords | Custom SIT confidence test (Topic 2) |
| Public-Newsletter | Nothing sensitive | Negative control |
| False-Positive-Order-Numbers | 16-digit order numbers | DLP false-positive tuning (Topic 7) |

All names and numbers are invented. No real data is used anywhere in this lab.

### 7. Tested Daniel's access, and found extra Entra roles
Signed in as **daniel@blanny.us**:

![Daniel's Audit page: no Start recording button](screenshots/01-daniel-audit-page.png)
![Daniel blocked from Sensitivity labels](screenshots/01-daniel-labels-denied.png)
![Daniel's My permissions](screenshots/01-daniel-my-permissions.png)

Audit Reader works as intended, but *My permissions* showed three role groups I never assigned, each **Mapped from Entra ID**. In Entra (**Users → Daniel Arinze → Assigned roles → Active assignments**), Daniel holds **10 active, directly assigned Entra roles** left over from earlier labs: AI Administrator, AI Reader, Application Administrator, Application Developer, Agent ID Administrator, Agent ID Developer, Agent Registry Administrator, Attribute Assignment Administrator, Attribute Definition Administrator, and Cloud Device Administrator (scoped to one device). One or more of these maps into the Purview role groups above. I didn't confirm which role maps to which group.

This is the same lesson as step 3, from the other side: **check My permissions before you assume someone has only what you gave them in Purview.** I haven't removed the roles, because they may still be needed for the other lab repos.

### 8. Final retry, and audit turned itself off again
Before moving on to Topic 5, I retried the audit search at about 16:18 UTC. The Purview portal was returning HTTP 503 (*"Our services aren't available right now"*) on every page, so I used `Search-UnifiedAuditLog` in Exchange Online PowerShell ([`scripts/finish-topics-1-2-4.ps1`](scripts/finish-topics-1-2-4.ps1)), and then again over a shorter range ([`scripts/finish-topic4-retry.ps1`](scripts/finish-topic4-retry.ps1)):

| Time (UTC) | Check | Result |
|---|---|---|
| ~16:18 | `Search-UnifiedAuditLog`, last 2 days | ❌ *"Failed to process request via Sync Search mode … BadRequest"*, 0 records |
| ~16:35 | `Search-UnifiedAuditLog`, last 3 hours | ❌ Same error, 0 records |
| ~16:35 | `Get-AdminAuditLogConfig` | **`UnifiedAuditLogIngestionEnabled : False`** |
| ~16:37 | Purview Audit page (portal back up) | *"Sorry, we're having trouble figuring out if activity is being recorded"*; the search list shows *"Failed to load data"* |

So the setting that read `True` at 14:43 UTC read `False` again two hours later. **I didn't change it**: nothing in this lab sets it to `False`, and none of the scripts run in between touch it. **Why it went back is unknown.** My guess is that the same backend problem behind the "dehydrated" error (see 4b) left the change half-applied, but that isn't confirmed.

**What failed and why, in short:**
- **Audit search:** failed every time, through both the portal and PowerShell. The confirmed reason at 16:35 UTC is that ingestion was off. Why it turned off is unknown.
- **Daniel's audit search:** not tested, for the same reason. His access was otherwise tested in step 7.

I'm closing this topic here rather than waiting. Topic 10 (Audit investigations) needs a working audit log anyway, so the plan is: re-run [`scripts/enable-audit.ps1`](scripts/enable-audit.ps1), check the value over a few hours, and open a Microsoft support request if it reverts again.

### 9. Later readings (Topic 7)
| Time (UTC) | `UnifiedAuditLogIngestionEnabled` | Note |
|---|---|---|
| 18:09 | True | Nothing changed by me since 16:35 (False) |
| 18:25 | False | |
| 18:27 | False | `Set-AdminAuditLogConfig … $true` said *"no settings … have been modified"* |
| 18:33 | False | Same again |
| 19:23 | True | Before Topic 10, read-only check (`check-audit-config.ps1`). Nothing changed by me since 18:33. `AdminAuditLogEnabled` True, `IsDehydrated` False |

Setting it reports "already on" while reading it reports "off". See [Topic 7](07-dlp-alerts-investigation.md); still carried to Topic 10.

## Verification

| Check | Result |
|---|---|
| Daniel is in Audit Reader | ✅ Shown on the role group's Members tab |
| Admin access comes from Entra role mapping | ✅ My permissions shows "Mapped from Entra ID = Yes" |
| Audit recording turned on | ❌ **Didn't stay on.** `True` at 14:43 UTC (fourth attempt, 14:27 UTC; see 4d), but **`False` again at 16:35 UTC** (see 8). Earlier: `False` at 13:49 and 14:15 UTC. The portal's Audit page never showed a working state |
| First audit search returns results | ❌ **Failed.** Portal search (first try) and `Search-UnifiedAuditLog` (16:18 and 16:35 UTC) all errored with 0 records (see 8) |
| Daniel can open Audit but can't turn it on | ✅ Signed in as Daniel: the Audit Search page loads with the same "trouble figuring out" message, but **no Start recording button** (the admin sees one). The search form is disabled because audit is off, so an actual search is **untested** (carried to Topic 10) |
| Daniel can't manage sensitivity labels | ✅ Opening Sensitivity labels gives *"Looks like you don't have the right permissions to view this page"* |
| Daniel's Purview access is least privilege | ❌ **No.** *My permissions* shows Audit Reader (direct, as assigned) **plus** Compliance Manager Administrators, Data Security AI Admins and Data Security AI Viewers, all **Mapped from Entra ID** (see 7) |

## Troubleshooting

| Problem | Cause | Fix |
|---|---|---|
| Audit page: "trouble figuring out if activity is being recorded", search form disabled | Audit/organization customization not set up in this trial tenant (the page asked for org setup when I started recording) | Clicked **Start recording user and admin activity** → **Complete organizational setup → Yes** |
| After a page reload, the Start recording button and the "trouble figuring out" message came back, and the job list showed "Failed to load data" | **Unresolved.** The portal can't confirm the audit state. The org setup may still be in progress, which Microsoft says can take up to about 60 minutes. Not confirmed. | Check with `Get-AdminAuditLogConfig \| fl UnifiedAuditLogIngestionEnabled` in Exchange Online PowerShell, then retry the portal later |
| PowerShell showed `UnifiedAuditLogIngestionEnabled : False` after the portal's Start recording | **Confirmed:** the portal click finished the org setup but did not turn on ingestion | Run `Set-AdminAuditLogConfig -UnifiedAuditLogIngestionEnabled $true` |
| `Set-AdminAuditLogConfig` failed with `InvalidOperationInDehydratedContextException`, although `Get-OrganizationConfig` showed `IsDehydrated : False` | **Unresolved.** At first this looked like propagation delay, but it still failed 40 minutes later, and `Enable-OrganizationCustomization` itself replies that the organization is *already* enabled. The tenant's backend state was inconsistent. The root cause is on Microsoft's side and isn't confirmed. | **Resolved by waiting:** the same command succeeded at 14:27 UTC, about 1 h 20 min after the first attempt, and the setting read `True` at 14:43 UTC (see 4d). If it still fails after several hours, open a Microsoft 365 admin center support request and quote both error messages |
| Portal's **Start recording** removed the button and enabled search, but auditing stayed off | **Confirmed** from the browser network log: the button's API call returned HTTP 500 with the dehydrated error, and the setup call returned 500 with "already enabled". The portal didn't show either error. | Don't trust the button disappearing. Check `Get-AdminAuditLogConfig`, or the browser's network log |
| Daniel had Purview role groups I never assigned (Compliance Manager Administrators, Data Security AI Admins/Viewers) | **Confirmed:** Daniel holds 10 directly assigned Entra admin roles from earlier labs, and Entra roles are mapped into Purview role groups | Remove the roles Daniel doesn't need in Entra (pending a decision), then recheck My permissions |
| First audit search failed: "Error with the inputs provided…"; later `Search-UnifiedAuditLog` failed with *"Failed to process request via Sync Search mode … BadRequest"* | **Partly confirmed.** At 16:35 UTC ingestion read `False`, which on its own explains the failure. My inputs were only a date range, with no IP or site filters. | Get ingestion to stay `True`, then search again (Topic 10) |
| `UnifiedAuditLogIngestionEnabled` went from `True` (14:43 UTC) back to `False` (16:35 UTC) without any change from me | **Unknown.** Possibly the same backend state as the dehydrated error. Not confirmed. | Re-run `enable-audit.ps1` and check it over several hours. If it reverts again, open a Microsoft 365 support request with the timestamps above |
| Purview portal returned HTTP 503 on every page at 16:16 UTC | Microsoft-side outage. It was back by about 16:30 UTC | Used PowerShell for the same checks |

## Takeaways
- Use Purview role groups for least privilege. An Entra role like Compliance Administrator grants far more than "read the audit log".
- Entra admin roles show up in Purview as *mapped* role groups, so to see where someone's access really comes from, check the **My permissions** tab.
- Don't assume auditing is on in a new tenant: check it first, because audit data from before it was turned on can't be recovered.
- Turning on audit in a new tenant can trigger a one-time organization setup, and searches may fail or come back empty until it has finished.
- Read the audit setting more than once. Here it read `True` and then went back to `False` two hours later, with no change from me.
- When a portal button "works" but nothing changes, the browser's network log shows the real API response. Here it showed two hidden HTTP 500 errors.
