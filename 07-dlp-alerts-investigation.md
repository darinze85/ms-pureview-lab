# 07 – DLP alerts and investigation

**Status:** ✅ Closed, with one open failure: false positive found, tuned and verified (before/after, plus a regression check) ✅. ❌ No DLP alert to triage: the unified audit log kept turning itself off, so no rule matches were recorded and no alert was raised
**Date:** 2026-12-04

## Concepts

### Where DLP alerts come from
- A DLP rule can **generate an alert** when it matches (here: severity Medium, sent to the lab admin).
- Alerts show in **Purview → Data Loss Prevention → Alerts** and in the **Microsoft Defender** alert queue.
- They are built from **DLP rule-match events in the unified audit log**. If audit ingestion is off, the match still happens (the user is still blocked), but nothing is recorded, so there's no event, no Activity explorer entry and no alert.

### Triage, then tune
Triage means opening the alert and checking who, what, where, which rule and which sensitive info type (SIT) matched, and how many instances. If the content turns out to be harmless, it's a **false positive**, and the rule should be tuned so it doesn't fire on that content again, without weakening it for real data. Common ways to tune:

| Option | Effect | Trade-off |
|---|---|---|
| Raise the confidence level | Fewer weak matches | Doesn't help when the false positive is High confidence (as here) |
| Raise the instance count | Ignores items with only a few matches | Also ignores real data in small amounts |
| **Exception for a specific SIT** | Skips content that matches a narrow "known harmless" pattern | Content with both real and harmless matches is also skipped (see below) |
| Exception by file name or location | Simple | Easy to bypass by renaming or moving |

## Configuration

### 1. Looked for an alert from Topic 5
| Time (UTC) | Where | Result |
|---|---|---|
| ~18:10 | Purview DLP → Alerts | No data. The time filter's end is capped at the next full hour and resets to an earlier hour on every page load, so I widened it to 2:00 PM local by hand |
| ~18:25 | Defender → Alerts | No DLP alerts (only an older, unrelated alert from a previous lab) |
| 18:26 | [`scripts/check-dlp-events.ps1`](scripts/check-dlp-events.ps1) (read-only) | Audit **False**. `Search-UnifiedAuditLog` for DLP record types failed (*"Sync Search mode … BadRequest"*). Activity explorer DLP rule matches in the last 6 h: **0**. Rule alert settings correct (alert on, Medium) |

So the Topic 5 block at 18:02 was never recorded. Audit read True at 18:09 but False at 16:35 and again at 18:25, and I can't tell which state it was in at 18:02.

### 2. Found a false positive
QA teams keep the payment providers' **published test card numbers** (4111 1111 1111 1111 and similar). They pass the card-number checksum and look exactly like real cards, but they can't be charged. I created [`QA-Test-Cards.txt`](sample-data/QA-Test-Cards.txt) in Daniel's OneDrive and tried to share it with an external tester address.

**Before (18:24 UTC):** blocked in the share dialog, *"This item contains sensitive information. It can't be shared with people outside your organization."* Send was disabled.

![Before: QA test cards blocked](screenshots/07-before-share-blocked-qa-test-cards.jpg)

### 3. Tuned the rule
[`scripts/tune-dlp-false-positive.ps1`](scripts/tune-dlp-false-positive.ps1):
1. Created a custom SIT, **`Lab - Published test card numbers`**: a keyword list of 6 well-known test numbers, each with and without spaces (12 terms), uploaded as a small rule package.
2. Tested both sample files with `Test-DataClassification`:

| File | Credit Card Number | Lab - Published test card numbers |
|---|---|---|
| QA-Test-Cards.txt | 5, High | 5, High |
| Fake-Payment-Cards.txt | 5, High | **no match** |

3. Added the SIT to the rule as an **exception**, then read the rule back:

| | Rule `Cards shared outside the organization`, exceptions |
|---|---|
| Before | none |
| After (18:36 UTC) | Content contains `Lab - Published test card numbers`, 1 or more, High confidence |

### 4. Retested
| Time (UTC) | Test | Result |
|---|---|---|
| ~18:37 | Edited QA-Test-Cards (added one more test number) before retrying | The file had been classified before the new SIT existed, so I forced a rescan. I didn't test whether the unedited file would still have been blocked |
| 18:38 | Shared QA-Test-Cards again | **Allowed.** Only the normal "outside of your organization" note; invite sent |
| ~18:40 | **Regression:** new file `Fake-Payment-Cards-Regression.txt` with the fake (non-test) card list | Not blocked yet. The file had been saved about a minute before and hadn't been scanned. Closed without sending |
| 18:43 | Same file, after the red policy icon appeared in the file list | **Blocked**, same message as before |

![After: QA test cards allowed](screenshots/07-after-share-allowed-qa-test-cards.jpg)
![Regression: real-looking cards still blocked](screenshots/07-after-regression-still-blocked.jpg)

## Verification

| Check | Result |
|---|---|
| DLP alert from Topic 5 or 7 exists and was triaged | ❌ No alert in Purview or Defender at 18:10, 18:25 and 18:44 UTC |
| DLP matches recorded (audit / Activity explorer) | ❌ 0, audit search failed while ingestion was off |
| Rule alert configuration | ✅ Alert on, severity Medium |
| False positive reproduced (before) | ✅ 18:24 |
| New SIT matches test numbers only | ✅ `Test-DataClassification`: QA file yes, fake card file no |
| Exception added to the rule | ✅ Read back at 18:36 |
| False positive fixed (after) | ✅ 18:38, share allowed |
| Real-looking card data still blocked | ✅ 18:43 |
| Audit turned back on | ❌ `Set-AdminAuditLogConfig` at 18:27 and 18:33 said *"no settings … have been modified"*, yet `Get-AdminAuditLogConfig` read **False** both times |

## Troubleshooting

| Problem | Cause | Fix |
|---|---|---|
| No DLP alerts at all | **Confirmed:** the unified audit log was off when checked (16:35, 18:25, 18:27, 18:33), and alerts are built from audit events. Whether it was off at the exact moment of each block isn't known | Not fixed. Carried to Topic 10 with the audit problem from Topic 1 |
| Audit can't be turned back on | Unknown. Setting it to True reports "no settings modified", as if it were already on, while reading it back says False. The tenant contradicts itself, as in Topic 1 | Topic 10: recheck over several hours; open a Microsoft support request if it persists |
| Alerts page time filter ends before "now" | The end time list stops at the next full hour and resets on reload | Set the end time by hand, or use the Defender alert queue |
| Confirmation prompt couldn't be answered | The terminal panel didn't pass keystrokes to the PowerShell prompt | Added `-Confirm:$false` to `Set-DlpComplianceRule` and reran (the script skips what already exists) |
| Existing file classified before the new SIT existed | Classification is stored when a file is scanned; it isn't redone just because a SIT is added. Whether that would have kept this file blocked wasn't tested | Edited the file to force a rescan before retesting |
| A brand-new file with card numbers could be shared before it was scanned | **Observed** about a minute after saving; blocked once scanned. Expected behavior: OneDrive scans new files shortly after upload | Not changed. SharePoint has a tenant setting that blocks external sharing of new files until they're scanned (`Set-SPOTenant -MarkNewFilesSensitiveByDefault BlockExternalSharing`). Not tested here |

## Known weakness of the tuning
The exception applies to the **whole item**. A document holding real card numbers **plus** one published test number would match the exception and could be shared. To reduce that risk in production:
- Limit the exception to a QA group or QA site (a separate rule), instead of the whole policy.
- Or keep blocking, but allow override with justification for QA users, so it's audited.
- Review the exception's matches periodically in Activity explorer (once audit works).

## Takeaways
- Check that the unified audit log is on and **stays** on before relying on DLP alerts, Activity explorer or audit search. All three failed here for the same reason.
- Fix the false positive at the classifier level with a narrow SIT, then **prove both sides**: the harmless file is allowed, real-looking data is still blocked.
- After adding a classifier, rescan (edit) existing test files before retesting, so the result reflects the new classifier.
- New files can be shared in the short window before the first scan. Know the tenant setting that closes that gap.
