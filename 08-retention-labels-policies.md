# 08 – Retention labels and policies

**Status:** 🟡 Configured, waiting on distribution. Retention label, label policy and retention policy created and read back ✅. ⏳ Applying the label by hand and the library default label are waiting on distribution: at 19:05 UTC the HR Team site had no labels available yet
**Date:** 2026-12-04

## Concepts

### Retention policy vs retention label
| | Retention policy | Retention label |
|---|---|---|
| Applies to | Everything in a location (a site, a mailbox, a group) | Individual items (a file, an email), or a library/folder default |
| Who applies it | Admin, automatically | Users by hand, a library default, or auto-apply rules |
| Granularity | Whole site or mailbox. **It can't target one library** | Per item, so different documents in one library can have different rules |
| Travels with the item | No | Yes, the label stays on the file if it's moved within Microsoft 365 |
| Visible to users | No | Yes, users see the label name on the file |

A label only reaches users once a **label policy** publishes it to locations. The label holds the rule (how long, what happens at the end); the label policy decides where it can be used.

### Retain vs delete
Both can **retain** (keep content even if a user deletes it), **delete** (remove it after a period), or both. I used **retain only**, with **no action at the end**, so nothing in the lab is ever deleted automatically.

When a retained file is edited or deleted in SharePoint, the original copy is kept in the site's hidden **Preservation Hold library** until the retention period ends.

### Retention doesn't apply instantly
Retention works on a schedule, not in real time:

| Step | Typical delay (Microsoft's guidance) |
|---|---|
| Policy distribution to locations | Status shows **Enabled (Pending)** until it reaches the locations, usually within hours |
| A published label showing up in SharePoint and OneDrive | Up to **1 day** |
| A published label showing up in Outlook | Up to **7 days** |
| Retention and deletion actions running on content | Background jobs that run every few days, not when a file changes |

So a retention test straight after setup usually shows "nothing yet". That isn't a failure.

### Preservation lock
A **preservation lock** makes a policy impossible to turn off or weaken, even by an admin (used for regulations like SEC 17a-4). I left it **off** so the lab can be cleaned up.

## Configuration
All times UTC (local time was UTC−5). Created in the Purview portal (**Data Lifecycle Management**).

### 1. Retention label: `Lab - Retain 1 year`
Created at 18:55.

| Setting | Value |
|---|---|
| Behavior | **Retain items for a specific period** |
| Period | **1 year**, counted from **when the item was created** |
| At the end of the period | **Deactivate retention settings** (no action, nothing deleted) |
| Description for users | "Keeps this item for 1 year after it was created. You can still edit it, and deleted copies are kept." |

![Retention label details](screenshots/08-retention-label-details.jpg)

### 2. Label policy: `Lab - Retention label policy (HR Team)`
Published at 18:58.

| Setting | Value |
|---|---|
| Label | `Lab - Retain 1 year` |
| Locations | **Microsoft 365 Group mailboxes & sites: HR Team only**. Exchange, SharePoint classic sites and OneDrive off |
| Preservation lock | No |

Choosing the Microsoft 365 group location covers both the HR Team group mailbox and its connected team site, so the label is offered only there.

![Label policy details](screenshots/08-label-policy-details.jpg)

### 3. Retention policy: `Lab - HR Team retain 1 year`
Created at 19:01.

| Setting | Value |
|---|---|
| Scope | Static |
| Locations | **Microsoft 365 Group mailboxes & sites: HR Team only** |
| Retention | Keep content for **1 year**, counted from **when it was last modified** |
| At the end of the period | **Do nothing**. The wizard's default was *Delete items automatically*; I changed it |
| Preservation lock | No |

The brief asked for retention on one SharePoint library. A retention **policy** can't be narrower than a whole site, so the policy covers the HR Team site, and the label (step 1) is the per-library and per-item tool: it can be set as the default label on the Documents library.

![Retention policy details](screenshots/08-retention-policy-details.jpg)

### 4. Applying the label to items (waiting on distribution)
| Time | Check | Result |
|---|---|---|
| 19:05 | Labels available to the HR Team site (SharePoint REST `GetAvailableTagsForSite`, signed in as Daniel) | **None yet**. Expected: the label policy was 7 minutes old, and publishing to SharePoint can take up to a day |
| 19:05 | Daniel uploading a test file to HR Team → Documents | **Refused (403)**. Daniel only has **read** access to HR Team (site visitor), so he can't add or label files there |
| 19:05 | Portal status of both policies | **Enabled (Pending)** |
| 19:08 | [`scripts/check-retention.ps1`](scripts/check-retention.ps1) (read-only, PowerShell) | Label: `RetentionAction Keep`, 365 days from `CreationAgeInDays`. Retention policy rule: `Keep`, 365 days from `ModificationAgeInDays`. Both policies `Enabled True`, `Mode Enforce`, **`DistributionStatus Pending`**, no distribution errors |

Still to do once the label shows up (as the site owner, since Daniel is read-only):
1. Upload a dummy file to HR Team → Documents and apply `Lab - Retain 1 year` by hand from the file's details pane.
2. Set the label as the **default retention label** for the Documents library (Library settings → *Apply label to items in this list or library*).
3. Edit and then delete the labelled file, and check that the original copies appear in the **Preservation Hold library** and can't be removed.

Rerun `check-retention.ps1` for that recheck: `DistributionStatus` should change from `Pending` to `Success`.

## Verification

| Check | Result |
|---|---|
| Retention label exists, retain only, 1 year from creation, no end action | ✅ Portal, 18:55; PowerShell 19:08 (`Keep`, 365 days, `CreationAgeInDays`) |
| Label published to HR Team only | ✅ Label policy details, 18:58 |
| Retention policy on HR Team only, 1 year from last modified, no deletion | ✅ Policy details, 19:01; PowerShell 19:08 (`Keep`, 365 days, `ModificationAgeInDays`) |
| Nothing set to delete content automatically | ✅ Label: deactivate at end. Policy: do nothing at end |
| Preservation lock off on both policies | ✅ "No" |
| Policies distributed to HR Team | ⏳ `DistributionStatus Pending` at 19:05 (portal) and 19:08 (PowerShell), no errors |
| Label available in the HR Team site | ⏳ Not yet at 19:05 |
| Label applied by hand to a file | ⏳ Waiting on the label |
| Library default label | ⏳ Waiting on the label |
| Retained copies kept in the Preservation Hold library | ⏳ Not tested yet |

## Troubleshooting

| Problem | Cause | Fix |
|---|---|---|
| Wizard's end-of-period action defaulted to *Delete items automatically* | **Confirmed:** that's the wizard's default for "retain for a specific period" | Changed to *Do nothing*. Always read this step before finishing: a 1-year policy with the default would start deleting HR content after a year |
| "New retention policy" wasn't visible | **Confirmed:** in a narrow browser window the toolbar moves some commands under **…** | Opened it from the … menu |
| No label to apply in HR Team | **Expected:** the label policy was minutes old; publishing to SharePoint takes up to a day | Recheck later. Not a failure |
| Daniel couldn't upload to HR Team (403) | **Confirmed:** Daniel's permissions on the site are read-only (visitor) | Do the item test as the site owner, or add Daniel as a member. I didn't change membership, because HR Team also scopes the Topic 5 DLP policy |
| Retention policy can't target a single library | **Confirmed:** SharePoint retention policies work at the site level | Policy on the site, plus the label as the library default |

## Takeaways
- Use a **retention policy** for a baseline across a whole location, and **retention labels** for exceptions on specific items or libraries.
- Retention is scheduled, not instant. Record the time of every change and plan a recheck, instead of reading "nothing yet" as a failure.
- Read the end-of-period step: the wizard defaults to deletion.
- Leave preservation lock off unless a regulation requires it. Once on, even an admin can't remove the policy.
- Check who can actually write to the target site before planning a user test.
