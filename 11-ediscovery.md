# 11 – eDiscovery (case, custodian, hold, search, export)

**Status:** 🟡 Case, custodian, hold, search and export done ✅. Hold removal started on Dec 6 and is recorded below. ⏳ The hold is stuck in *PendingDeletion*: it never finished deploying, so it isn't preserving anything, but it can't be deleted until Microsoft's back end releases it.
**Date:** 2026-12-05

## Scenario
"Did the test user send payment card data outside the company?" The evidence is the dummy card-number emails and files from the DLP topics (5 and 7), in **daniel@blanny.us**'s mailbox and OneDrive.

## Concepts

### The eDiscovery workflow
| Step | What it does | In this lab |
|---|---|---|
| **Case** | A container that keeps the hold, searches and exports for one matter together, with its own access list | `Lab - Topic 11 card data investigation` |
| **Custodian / data source** | The person whose content is relevant, and their locations (mailbox, OneDrive) | daniel@blanny.us |
| **Hold** | Preserves content in place: the user can still delete or edit, but a copy is kept (in the mailbox's Recoverable Items or the site's Preservation Hold library) until the hold is removed | Whole mailbox and OneDrive, no query |
| **Search** | A KQL query over the locations; returns counts first, then items | 4 keyword phrases |
| **Export** | Packages the matching items (PST for mail, native files for OneDrive) plus a report, for download | Items with report |

### Hold vs retention
A retention policy (Topic 8) is a standing rule for everyone. A **case hold** is for one matter and one set of people, and it **overrides** deletion from retention: while a hold is on, nothing in those locations is permanently deleted, even if a retention label or policy says to delete it. That's why holds come off **first** in the exit plan.

### The new eDiscovery experience
In 2025 Microsoft merged Content Search, eDiscovery (Standard) and eDiscovery (Premium) into one **eDiscovery** page in the Purview portal. Things that changed and showed up in this lab:
- Custodians are added as **data sources** on the search (a person, their mailbox and OneDrive), not on a separate tab.
- Searches created in PowerShell (`New-ComplianceSearch`) run and return results but **don't show up** in the case's Searches tab, so I ran the search in both places.
- Starting a search in PowerShell needs a **search-only session**: `Connect-IPPSSession -EnableSearchOnlySession` (module 3.9.0+).

## Configuration
All times UTC (local time was UTC−5). PowerShell first, then the portal.

### 1. Role
Creating cases needs the **eDiscovery Manager** role group. The admin wasn't in it, so [`ediscovery-setup.ps1`](scripts/ediscovery-setup.ps1) added it (08:04). It's on the exit list.

### 2. Case, hold and search in PowerShell
[`scripts/ediscovery-setup.ps1`](scripts/ediscovery-setup.ps1) skips anything that already exists, and builds the OneDrive URL from the signed-in tenant at run time so no tenant name is stored in the script.

| Object | Name | Settings |
|---|---|---|
| Case | `Lab - Topic 11 card data investigation` | eDiscovery case |
| Hold policy | `Lab - Topic 11 hold (Daniel)` | Mailbox daniel@blanny.us + his OneDrive, enabled |
| Hold rule | `Lab - Topic 11 hold (Daniel) rule` | No query, so **everything** in the two locations is held |
| Search | `Lab - Topic 11 search (card data)` | Same two locations, query below |

Query (KQL):
```
"DLP test" OR "Fake-Payment-Cards" OR "QA-Test-Cards" OR "Credit Card Number"
```
The first three are subjects and file names from the DLP tests; the last catches the label text in the dummy files.

[`scripts/ediscovery-run-search.ps1`](scripts/ediscovery-run-search.ps1) then started the search in a search-only session and read back the results and the hold (08:11–08:14):

```
Search: Completed
  items: 28 | size: 646343 bytes | unindexed: 4 | errors: (none)
  Location: daniel@blanny.us, Item count: 25
  Location: https://<tenant>-my.sharepoint.com/personal/daniel_blanny_us, Item count: 3
Hold: Enabled True | DistributionStatus Pending
  Exchange and SharePoint: PolicySyncTimeout, "It might take an additional 2 hours ... check back in a couple hours."
Hold rule: query '' (empty = hold everything)
Case: Status Active | CaseType eDiscovery
```

### 3. The same in the portal
**eDiscovery → Cases → Lab - Topic 11 card data investigation**

- **Hold:** the case's Holds tab shows the hold as **On** with both locations.
- **Search:** `Card data sent by Daniel`, with the same query and **daniel@blanny.us** added as a data source (mailbox and OneDrive). *Run query* with statistics, 08:20–08:22.

![Case hold policy](screenshots/11-case-hold-policy.jpg)
![Custodian added as a data source](screenshots/11-case-data-source-custodian.jpg)
![Search statistics: 28 matches](screenshots/11-search-statistics.jpg)

### 4. Export
From the search: **Export**, name `Lab - Topic 11 export (card data)`, created 08:24.

| Setting | Value |
|---|---|
| Items | Indexed items that match the search query (the default) |
| Export type | Items with items report |
| Mail format | PSTs where possible |
| Conversations | Organized into HTML transcripts (default) |
| Cloud attachments | Included, latest version (default) |

Progress is tracked in **Process manager** on the search. The export **completed at 08:25:52, after 1 min 37 s**, with three packages:

| Package | Size | What it is |
|---|---|---|
| `Items.001…` | 5.5 KB | The OneDrive files, in their native format |
| `PSTs.001…` | 1,010 KB | The mailbox items as a PST |
| `Reports-…` | 10.87 KB | Item report: one row per exported item, with location and status, used to check the export is complete |

The packages are bigger than the 631 KB the search estimated, because PST has its own overhead and the default settings add conversation transcripts and linked cloud attachments.

![Export completed with three packages (creator's address blurred)](screenshots/11-export-packages.jpg)

The packages stay in the case for download. I didn't commit them to this repo: an export is evidence, so it's kept with the case, not copied around.

## Verification

| Check | Result |
|---|---|
| Case exists and is active | ✅ `Get-ComplianceCase`: Active, eDiscovery |
| Custodian / data source added | ✅ Portal, daniel@blanny.us with mailbox and OneDrive |
| Hold on the custodian's mailbox and OneDrive | ✅ Enabled, portal shows **On**; ⏳ `DistributionStatus` still *Pending* at 08:14 |
| Search with a query returns the test data | ✅ 28 items (25 mail, 3 OneDrive), same in PowerShell and the portal |
| Export | ✅ Completed 08:25:52, three packages (items, PST, report) |
| Hold removed and recorded | 🟡 Removal requested Dec 6 00:07 UTC with [`scripts/remove-hold.ps1`](scripts/remove-hold.ps1). At 01:08 the policy was still listed: *Mode PendingDeletion*, *DistributionStatus Error*. Recheck; open a support case if it's still there after a day |

The 28 items match what the DLP topics sent: the test emails in Daniel's mailbox (including sent items and DLP notifications that quote the subject) and the three test files in his OneDrive. **4 unindexed** items are counted separately; unindexed items (for example, file types Purview can't read, or files over the size limit) can't be matched by keywords and are exported only if you ask for them.

## Troubleshooting

| Problem | Cause | Fix |
|---|---|---|
| `New-ComplianceCase` access error on the first run | **Confirmed:** creating cases needs the eDiscovery Manager role group | Added the admin to it; reran |
| `New-CaseHoldPolicy`: "Policy … failed to be deployed … retry the policy operation after some time" | **Likely** a timing error on a new policy; the policy existed afterwards but without its rule | The script now creates whatever is missing (policy, then rule) and retries distribution only if the status isn't Success or Pending |
| `Start-ComplianceSearch`: "AADSTS500011: The resource principal named https://cpfdwebservicecloudapp.net was not found" | **Confirmed** by the error text: since 2025 starting a search needs a search-only session | `Connect-IPPSSession -EnableSearchOnlySession` (module 3.11.1 here) in a separate script |
| Checking role membership with `Get-RoleGroupMember` said "not a member" when the admin was one | Not investigated; the member list didn't return a matching UPN | Try `Add-RoleGroupMember` and treat "already a member" as success |
| The PowerShell search didn't appear in the case's Searches tab | **Confirmed** by looking: the new eDiscovery page lists only searches created there | Created the same search in the portal for screenshots and export |
| Hold `DistributionStatus`: *PolicySyncTimeout*, then *Pending* | **Confirmed** by Microsoft's message: deployment can take a few hours | Waited; checked again in the final cleanup |
| `Remove-CaseHoldPolicy`: *"Policy … failed to be deployed … retry the policy operation after some time"* (Dec 6 00:07) | **Confirmed** by the before-reading: the hold itself had never deployed (*DistributionStatus Error*). The delete request was accepted anyway and put the policy in *PendingDeletion* | Retried later, below |
| `-ForceDeletion`: *"A case hold policy that contains rules can't be force deleted"* | **Confirmed:** force deletion needs the rule removed first | Tried to remove the rule first |
| `Remove-CaseHoldRule`: *"We cannot remove rule … since it is already in pending deletion state"* | **Confirmed:** the rule was already being deleted along with the policy, so it can't be removed by hand, and the policy can't be force deleted while the rule exists. Nothing more can be done from PowerShell | Waited; the script retried every minute for 30 minutes without success |
| `Set-CaseHoldPolicy -RetryDistribution` had no effect | **Confirmed** by Microsoft's message: if it's been more than 2 hours since the distribution timeout, contact support | Recorded. Next step is a support case if the policy is still listed after 24 hours |
| eDiscovery showed 0 cases in the browser | **Confirmed:** the browser was signed in as the test user, who has no eDiscovery role | Signed in as the admin |

## Exit plan
Holds override retention and block deletion, so the order matters:
1. Remove the hold: `Remove-CaseHoldPolicy -Identity 'Lab - Topic 11 hold (Daniel)' -Confirm:$false`, and confirm it's gone (holds can take up to a day to release). **Done Dec 6 00:07 UTC; still PendingDeletion at 01:08.** Recheck with `Get-CaseHoldPolicy -Case 'Lab - Topic 11 card data investigation'`; if it's still listed after 24 hours, open a support case. The case can't be deleted until the hold is gone.
2. Delete the searches and the export.
3. Close, then delete the case.
4. Remove the admin from eDiscovery Manager.

## Takeaways
- Put the hold on **before** telling anyone about the investigation; the hold is what keeps a user from deleting the evidence.
- Search counts first, export second. Statistics are cheap and tell you whether the query is too broad before you package anything.
- Check unindexed items. Keyword searches can't see them, and "no results" isn't proof of nothing.
- The new eDiscovery page and PowerShell don't fully see each other's searches; pick one per case, or expect to duplicate.
- A hold is the hardest thing to clean up in a tenant, so it goes first in the exit plan. Here a hold that never deployed couldn't be deleted either: check a hold's deployment status right after you create it, not at cleanup time.

Not used: Teams (no Teams in the license), review sets and Premium analytics beyond what the brief asks for, and anything that needs Azure pay-as-you-go billing.
