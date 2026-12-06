# 09 – Records management

**Status:** 🟡 Record label created, published and **tested** ✅: a member labelled a file as a record, and editing, deleting and removing the label were all blocked. ⏳ The disposition review needs the 1-day period plus Microsoft's background job (up to 7 days)
**Date:** 2026-12-04

## Concepts

### Retention label vs record label
A **record label** is a retention label with one extra setting: **Mark items as a record**. That changes what people can do with the item while the retention period runs:

| Action on a SharePoint file | Retention label only | Record (locked) | Regulatory record |
|---|---|---|---|
| Edit the content | Yes | **No** | **No** |
| Edit properties (metadata) | Yes | Yes | No |
| Delete the item | Yes, but a copy is kept | **No** | **No** |
| Remove or change the label | Yes | **Only admins for the site** | **No one, not even an admin** |
| Turn off or weaken the label | Yes | Yes | No, only extend it |

*(From Microsoft's records management documentation. The "Record" column is what this lab will test.)*

A record can also be **unlocked** (if the label allows it) so it can be edited, then locked again; SharePoint keeps a version of each locked state.

### Why not a regulatory record
A **regulatory record** can't have its label removed by anyone and can't be weakened. It's for regulations like SEC 17a-4, and has to be turned on in PowerShell first. In a lab that must be cleaned up, that's a trap, so I didn't use it.

### Disposition review
At the end of the retention period, instead of deleting automatically, the item goes to **disposition review**: a named reviewer gets a task in **Records Management → Disposition** and decides to **approve disposal** (the item is deleted), **relabel** it, **extend** the period, or add reviewers. Every decision is logged, which gives **proof of disposition**: evidence of what was deleted, when, and who approved it.

Reviews can have up to 5 stages, each with its own reviewers, run in order.

### Timing
Like Topic 8, nothing here is instant: the label takes up to a day to reach SharePoint (Microsoft's wizard says "within a week" for most labels), and disposition is found by a background job that runs every few days after the retention period ends.

## Configuration
All times UTC (local time was UTC−5). Created in the Purview portal: **Records Management → File plan**.

### 1. Record label: `Lab - HR Record`
Created at 19:15.

| Setting | Value |
|---|---|
| Reference ID (file plan) | `LAB-HR-01` |
| Behavior | Retain items for a specific period |
| Period | **1 day**, counted from **when the item was created** |
| During the period | **Mark items as a record**, locked (not unlocked by default) |
| Regulatory record | No (the option isn't offered until turned on in PowerShell, and I left it off) |
| At the end of the period | **Start a disposition review** |
| Disposition stage | `Records manager review`, reviewer: the lab admin |
| Microsoft 365 Archive (pay-as-you-go) | Not ticked |

I chose **1 day** on purpose: long enough to test what a record blocks, and short enough that the disposition review comes up within days and the lab can be cleaned up. A real HR file plan would use years.

![Wizard: Mark items as a record](screenshots/09-record-label-mark-as-record.jpg)
![Disposition review stage (reviewer address blurred)](screenshots/09-disposition-review-stage.jpg)
![Record label details](screenshots/09-record-label-details.jpg)

The file plan shows the new label next to Topic 8's: **Is record: Yes**, **Is regulatory: No**, **Is unlocked by default: No**, **Disposition type: Review required**.

### 2. Label policy: `Lab - Record label policy (HR Team)`
Published at 19:19.

| Setting | Value |
|---|---|
| Label | `Lab - HR Record` |
| Scope | Static |
| Locations | **Microsoft 365 Group mailboxes & sites: HR Team only**. Exchange, SharePoint classic sites and OneDrive off |
| Preservation lock | No |

![Record label policy](screenshots/09-record-label-policy.jpg)

### 3. Disposition page access
| Time | Check | Result |
|---|---|---|
| ~19:12 | Opened **Records Management → Disposition** as the lab admin | Page loaded: "0 items". The admin can see disposition reviews without extra role assignments here |

### 4. Labelling a file as a record (waiting on distribution)
| Time | Check | Result |
|---|---|---|
| 19:20 | Labels available to the HR Team site (SharePoint REST `GetAvailableTagsForSite`) | **None yet**, neither Topic 8's label (published 18:58) nor this one |
| 19:20 | Portal status of the label policy | **Enabled (Pending)** |

Still to do once the label shows up (as the HR Team owner; Daniel only has read access, see [Topic 8](08-retention-labels-policies.md)):
1. Upload a dummy file to HR Team → Documents and apply `Lab - HR Record`.
2. As a **site member who isn't an owner**, try to edit, delete, and remove the label, and record each result.
3. As the owner, check what an admin for the site can still do (change the label).
4. After the 1-day period plus the background job, open **Disposition**, review the item, and approve disposal. Record the proof of disposition.

### Item test (Dec 6, as daniel@blanny.us, a member who isn't an owner)
First the access had to be fixed: the site gave group members read-only rights (see [Topic 8](08-retention-labels-policies.md#troubleshooting)).

| Time (UTC) | Action | Result |
|---|---|---|
| 01:36:00 | Uploaded `Lab-Record-Test.txt` | Got `Lab - Retain 1 year` from the library default (Topic 8) |
| 01:36 | Details pane → **Apply label** → `Lab - HR Record` | ✅ Applied. **Record status: Locked**, and a lock icon appears next to the file name |
| 01:36:43 | Edit the file | ❌ Blocked: *"The label that's applied to this item prevents it from being edited or deleted."* |
| 01:36:43 | Delete the file | ❌ Blocked, same message |
| 01:36:43 | Remove the label (set it to none) | ❌ Blocked, same message. The label still reads `Lab - HR Record`, version still 1.0 |
| 01:37 | Delete from the library page (… → Delete → Delete) | ❌ *"1 item wasn't deleted. This operation has been disabled by policy"* |

Edit, delete and label removal were tried through SharePoint's REST API from the signed-in browser session (same permissions as the page); the last delete went through the page so the user-facing message could be captured.

![Choosing the record label](screenshots/09-label-picker.jpg)
![Record status: Locked](screenshots/09-record-locked.jpg)
![Delete blocked by policy](screenshots/09-record-delete-blocked.jpg)

Compare with Topic 8: with a retain-only label the same user could edit and delete the file. **The record label is what changes what the user can do.**

## Verification

| Check | Result |
|---|---|
| Record label exists: record, not regulatory, locked, 1 day, disposition review | ✅ File plan and label details, 19:15 |
| Disposition stage with a reviewer | ✅ `Records manager review`, lab admin |
| Label published to HR Team only | ✅ Label policy details, 19:19 |
| Preservation lock off | ✅ "No" |
| Disposition page accessible to the reviewer | ✅ ~19:12 |
| Label available in HR Team | ✅ Dec 5 (`GetAvailableTagsForSite`), and in the details pane on Dec 6 |
| File labelled as a record | ✅ Dec 6 01:36, Record status **Locked** |
| What a user can no longer do (edit, delete, remove label) | ✅ All three blocked for a non-owner member |
| Owner can still change the label | ⏳ Not tested (needs an admin sign-in); planned at cleanup, as it's also how the record is released |
| Disposition review completed | ⏳ Needs a labelled item plus the retention period and the background job |

## Troubleshooting

| Problem | Cause | Fix |
|---|---|---|
| Wizard's end action defaulted to *Delete items automatically* | **Confirmed:** same default as in Topic 8 | Chose *Start a disposition review* |
| "You must select at least one reviewer for each stage" | **Confirmed:** choosing disposition review needs at least one stage with a reviewer | Added the stage `Records manager review` with the lab admin |
| Wizard's Next button didn't respond to a click on its position | Not investigated. Same as Topic 8 | Clicked the button through its accessibility reference instead |
| "Create label" and "Submit" showed *Submitting…* for about a minute | Not investigated. Both finished on their own ("Submitted successfully") | Waited; didn't click again, to avoid duplicates |
| The reviewer picker shows the admin's sign-in address | **Confirmed:** that's how the portal lists reviewers | Blurred it in the screenshot |

## Exit risk
Records are the feature most likely to **block cleanup**: a site can't be deleted while it holds items under retention, and a record can't be deleted by its users. To keep this removable:
- **Not regulatory**, so an admin can still remove the label.
- **1-day period with disposition review**, so a labelled test file can be disposed of within days.
- **Preservation lock off** on the label policy.

The test record is `Lab-Record-Test.txt` in HR Team → Documents (labelled Dec 6 01:36 UTC). Removal order is in the lab exit plan: dispose of (or have an admin remove the label from) every record first, then remove the label policy, then the label, and only then delete HR Team.

## Takeaways
- A record label is a retention label plus "mark as record". The difference shows up in what users can no longer do, which is the point of the test.
- Use regulatory records only when a regulation requires them. Even an admin can't undo them.
- Disposition review turns deletion into a decision with an audit trail, instead of a silent timer.
- Plan cleanup before creating records: short periods, no regulatory records, no preservation lock in a lab.
