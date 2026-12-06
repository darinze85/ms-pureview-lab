# 10 – Audit investigations

**Status:** ✅ All three questions answered from the unified audit log: **who shared, who downloaded and who deleted** a test file, with times to the second, exported to CSV. The audit fault carried from Topics 1 and 7 had cleared by Dec 5, but the first test (Dec 4) was never recorded. The portal searches confirmed two lessons: a search that runs before ingestion returns nothing, and a partial ObjectId doesn't match a SharePoint file's URL.
**Date:** 2026-12-05

## Concepts

### What the unified audit log is
One log for activity across Microsoft 365: SharePoint and OneDrive file actions, Exchange mailbox actions, Entra sign-ins, admin changes, Purview changes. Each record has **who** (`UserId`), **what** (`Operation`), **when** (`CreationTime`, UTC), **where from** (client IP, user agent) and **on what** (`ObjectId`, file name, target user). Standard audit (this E5 tenant includes Premium) keeps records for 180 days by default.

### Things that matter in an investigation
| Fact | Why it matters |
|---|---|
| **Ingestion delay** | Events don't appear at once. Microsoft says 60–90 minutes for most; here the share appeared after about 20 minutes, the download and delete later |
| **Ingestion must be on** | `UnifiedAuditLogIngestionEnabled`. If it's off when something happens, the event is **never** recorded; turning audit on later doesn't backfill |
| **Operation names** | "Deleted" is `FileRecycled` (to the recycle bin) or `FileDeleted`; sharing is `SharingSet`, `AddedToSecureLink`, `AnonymousLinkCreated` and others. Search for the whole family |
| **Least privilege** | Searching needs *Audit Reader* or *Audit Manager*, not global admin (Topic 1 gave Daniel Audit Reader) |

## Why this topic waited
Topic 1 turned audit on, but `UnifiedAuditLogIngestionEnabled` kept flipping back to `False` (Topics 1 and 7: False at 16:35, 18:25, 18:27 and 18:33 UTC on Dec 4; True at 19:23). On Dec 5 it read **True** at 07:53, 15:30, 15:46, 15:51 and 00:01, and records were arriving (100+ in 24 hours at 15:30, including Purview admin actions from Topic 14). Nothing was changed by me in between; the cause of the earlier flipping is still unknown. Microsoft documents that audit can take hours to start recording after it's turned on, which fits.

### The first test was lost
On Dec 4 Daniel uploaded, shared, downloaded and deleted `Audit-Test-Project-Falcon.txt` between 19:25 and 19:27 UTC. On Dec 5 at 15:46 the same search found 8 SharePoint file records in the tenant since Dec 4 19:20, but **none about that file**. The events happened while ingestion wasn't working and were never recorded. That's the key lesson of this topic: **audit isn't retroactive.**

![The Dec 4 share, which the audit log never recorded](screenshots/10-daniel-shares-test-file.jpg)

## The test (Dec 5)
Daniel, signed in to OneDrive in the browser, with a dummy file:

| Step | What Daniel did | Time (UTC, from the browser) |
|---|---|---|
| 1 | Uploaded `Audit-Test-Project-Orion.txt` (one line of dummy text) | 15:49:51 |
| 2 | Shared it with the lab admin through **Share** (internal, *can edit*) | ~15:50:34 |
| 3 | Downloaded it | 15:50:51 |
| 4 | Deleted it (to the recycle bin; restorable) | 15:51:06 |

![Daniel shares the test file with the admin (activity column blurred)](screenshots/10-daniel-shares-orion.jpg)

## Investigation

### PowerShell
[`scripts/audit-investigation.ps1`](scripts/audit-investigation.ps1) (Exchange Online PowerShell, read-only):
- `Search-UnifiedAuditLog` from a start time to now, with **three query shapes** (free text on the file name, `-RecordType SharePointFileOperation`, and `-Operations` with every share, download and delete operation), because one shape alone failed in Topic 1.
- Keeps only records whose `AuditData` mentions the file, and **re-searches every 5 minutes** until all three questions have an answer.
- Writes every matching record to a private CSV, and prints the answers with the admin's address masked.

```
pwsh ./scripts/audit-investigation.ps1 -FileName Audit-Test-Project-Orion.txt -StartUtc 2026-12-05T15:45:00Z
```

| Pass (UTC) | Records about the file | Operations |
|---|---|---|
| 15:51 | 0 | none yet |
| 15:56 | 0 | none yet |
| 16:10 | 3 | FileUploaded, SharingInheritanceBroken, **SharingSet** |
| Dec 6 00:01 (rerun) | **5** | FileUploaded, SharingInheritanceBroken, SharingSet, **FileDownloaded**, **FileRecycled** |

### The answers
```
2026-12-05 15:49:51Z  FileUploaded              by daniel@blanny.us  (OneDrive)
2026-12-05 15:50:34Z  SharingInheritanceBroken  by daniel@blanny.us  (OneDrive)
2026-12-05 15:50:34Z  SharingSet                by daniel@blanny.us -> [lab admin]  (OneDrive)
2026-12-05 15:50:51Z  FileDownloaded            by daniel@blanny.us  (OneDrive)
2026-12-05 15:51:06Z  FileRecycled              by daniel@blanny.us  (OneDrive)

Who shared it?      daniel@blanny.us at 15:50:34 (SharingSet)
Who downloaded it?  daniel@blanny.us at 15:50:51 (FileDownloaded)
Who deleted it?     daniel@blanny.us at 15:51:06 (FileRecycled)
```
(Client IPs are in the private export and removed here.)

How to read them:
- **SharingSet** with target *[lab admin]*, type *Member*, permission **Contribute**: shared internally with edit rights. **SharingInheritanceBroken** at the same second is the side effect: the file got its own permissions instead of inheriting the folder's. Together they're the evidence of a share.
- **FileDownloaded** is a download, not a view (`FileAccessed` would be a view).
- **FileRecycled** means the file went to the **recycle bin**, so it can still be restored for 93 days. `FileDeleted` (or a second-stage recycle) would be the stronger finding.
- Every time matches the test log to the second, so the log can be trusted for this activity.

### Export
[`exports/audit-who-did-what.csv`](exports/audit-who-did-what.csv): the five records with time, user, operation, record type, workload, file, folder, target user, permission and client type. The full export (`private/audit-investigation.csv`, with client IPs, user agents and full URLs) stays private: an audit export is evidence and personal data, and is handled like the eDiscovery export in Topic 11.

### Portal (Purview → Audit → Search)
Same question in the portal: **ObjectId** `Audit-Test-Project-Orion`, Dec 4 00:00 to Dec 5 23:30 UTC, search name *Topic 10 - Audit-Test-Project-Orion*.

![Portal search form](screenshots/10-portal-search-form.jpg)

| Search | Created (UTC) | Result |
|---|---|---|
| *Topic 10 - Audit-Test-Project-Orion* | 15:52 | Queued for over an hour, then **Completed, 0 results** (ran 2 min 46 s) |
| *Topic 10 - Orion (rerun)* | Dec 6 00:02 | **Completed, 2 results**, both the admin's own *AuditSearch* records for the first search, none of the file records |

![Portal rerun: only the AuditSearch records matched (user column blurred)](screenshots/10-portal-rerun-results.jpg)

The rerun explained both portal results:
- The two records are *Audit Search Created* (15:52) and *Audit Search Completed* (**15:55**) for the first search. So the first search finished at 15:55, before PowerShell first saw the share (16:10). It ran too early, and a portal search doesn't re-run later.
- The rerun still missed the five file records, which PowerShell had found by then. The **ObjectId** filter was given only part of the file name. The AuditSearch records matched because their item *is* the search name, which contains that text. The SharePoint records' ObjectId is the file's **full URL**, which the partial value didn't match.

The lesson for the portal: filter on the full file URL (or search by user and activity and then narrow), and check what a hit actually is before reading the count as an answer.

## Verification

| Check | Result |
|---|---|
| Audit ingestion on | ✅ `True` at every check on Dec 5 and Dec 6 |
| Records arriving | ✅ 100+ in 24 hours (15:30); this test's 5 records found |
| Who shared, downloaded, deleted | ✅ All three, to the second |
| Results exported | ✅ Cleaned CSV in the repo, full CSV private |
| Same answer in the portal | ⚠️ No: first search ran too early (completed 15:55, confirmed); rerun matched only AuditSearch records (partial ObjectId). PowerShell is the answer of record |
| Topic 1 carry-over: Daniel's own audit search as Audit Reader | ⏳ Not repeated; his access to the Audit page was confirmed in Topic 1 |

## Troubleshooting

| Problem | Cause | Fix |
|---|---|---|
| The Dec 4 test file has no audit records at all | **Confirmed** by searching: 0 records about the file, while other SharePoint records from that period exist. Ingestion wasn't working at 19:25 | Repeated the test on Dec 5 with a new file |
| `UnifiedAuditLogIngestionEnabled` flipped between True and False on Dec 4 | Not investigated beyond Topics 1 and 7. **Likely** a new-tenant backend delay; it's been stable since | Recheck before any audit-dependent test; open a support case if it flips again |
| Share appeared after ~20 min, download and delete much later | **Confirmed** by the passes above: events arrive separately, not as a batch | Search repeatedly; don't conclude "it didn't happen" from one early search |
| A `Search-UnifiedAuditLog` call hung for over 40 minutes; the script's time limit couldn't stop it | **Confirmed** by watching: no output after 16:10, process still running. The limit is checked only between searches | Stopped it with Ctrl-C and reran with no waiting (`-MaxMinutes 0`). A per-call timeout would need a background job |
| Times printed 5 hours late (e.g. 20:02 instead of 15:02) | **Confirmed:** `CreationDate` is already UTC, and the script converted it again as if it were local time | Removed the second conversion |
| Portal search sat in *Queued* for over an hour, then returned 0 | **Confirmed** by the rerun: its *Audit Search Completed* record is 15:55, before the events were ingested (~16:10) | Reran later; PowerShell gave the answer meanwhile |
| Portal rerun returned 2 hits, neither about the file | **Confirmed:** both were the admin's own *AuditSearch* records; a partial ObjectId matched the search name, not the file's full URL | Use the full file URL in ObjectId, or filter by user and activity; check what each hit is |
| Portal end date can't be set to tomorrow | **Confirmed:** future dates are disabled in the picker | Used today's date with end time 23:30 |
| Portal search list shows the searching admin's full address | **Confirmed** by looking | Results-list screenshots not saved unblurred |

## Exit plan
- `Audit-Test-Project-Orion.txt` and `Audit-Test-Project-Falcon.txt` are in Daniel's OneDrive recycle bin; empty them or let them expire (93 days). The admin's access link to Orion goes with the file.
- Portal audit searches expire on their own. Delete `private/audit-investigation.*` from the Mac at the end.
- Leave audit **on**; it's a baseline control, not lab clutter.

## Takeaways
- **Check that audit is recording before you need it.** It isn't retroactive: if ingestion is off when something happens, the evidence never exists.
- Audit data arrives in pieces and late. Search again before saying an event didn't happen.
- Search the whole family of operations (`SharingSet`, `AddedToSecureLink`, `AnonymousLinkCreated`…), not one name.
- Know what an operation proves: `FileRecycled` is restorable, `FileDownloaded` is a copy leaving the service, `SharingSet` plus the target and permission is who got access.
- Keep the full export (IPs, user agents) private; share only what the question needs.

Not used: Audit (Premium) intelligent insights such as `MailItemsAccessed` (no mailbox scenario in this topic), audit retention policies, and Teams (not licensed).
