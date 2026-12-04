# 02 – Data classification

**Status:** ✅ Closed: custom SIT built and tested ✅. Content explorer and Activity explorer **never showed the sample files** (see *Final recheck*): the files weren't actually in Daniel's OneDrive, and the audit log from Topic 1 was off
**Date:** 2026-12-04

## Concepts

### Sensitive information types (SITs)
A SIT is a pattern Purview uses to recognise sensitive content in email, files and chats. DLP, auto-labeling, retention and Content explorer all reuse the same SITs, so building one well pays off across the rest of the lab.

| | Built-in SITs | Custom SITs |
|---|---|---|
| Who makes them | Microsoft (publisher "Microsoft Corporation") | You |
| How many | 327 in this tenant before my change | 1 added here (count went to 328) |
| Examples | Credit Card Number, U.S. Social Security Number (SSN), EU Passport Number | `Lab - Employee ID` |
| Can you edit them? | No, but you can copy one and edit the copy | Yes |

### How a SIT pattern is built
- **Primary element:** the thing that must match. Usually a regex, a function (e.g. a Luhn checksum for card numbers), or a keyword list.
- **Supporting elements:** extra evidence, like nearby keywords ("employee ID", "badge"). It doesn't have to be there, but if it is, the match is more believable.
- **Character proximity:** how close the supporting evidence must be to the primary match. The default is 300 characters.
- **Confidence level:** each pattern is scored **Low (65)**, **Medium (75)** or **High (85)**. A SIT can have several patterns, for example "regex + keyword = High" and "regex alone = Low". Policies then decide which confidence level to act on.

Requiring supporting evidence for a high score is the main way to cut false positives: a bare 6-digit code shouldn't trigger a DLP block, but the same code next to "Employee ID" probably should.

### Classifiers in general
Besides SITs, Purview has **trainable classifiers** (machine learning that recognises *kinds* of document, like résumés or source code) and **exact data match (EDM)** classifiers, which match against an uploaded table of real values. This topic covers SITs only. EDM needs a real data source, and this lab uses dummy data.

### Explorers
- **Content explorer** shows *where* classified or labelled items are stored right now (Exchange, SharePoint, OneDrive), and how many there are per SIT and label. It needs its own role groups: **Content Explorer List Viewer** to see the list, and **Content Explorer Content Viewer** to open the items. Global Admin alone isn't enough.
- **Activity explorer** shows *what happened* to classified or labelled content (label applied, file copied, DLP rule matched). It reads from the **unified audit log**, so it shows nothing while auditing is off.

## Configuration

### 1. Reviewed the built-in SITs
**Purview → Information Protection → Classifiers → Sensitive info types (classic)**: 327 built-in types.

![SIT list](screenshots/02-sit-list.jpg)

I opened **Credit Card Number** to see how Microsoft builds one: a checksum (Luhn) function as the primary element, supporting keyword evidence, and more than one pattern at different confidence levels.

![Built-in credit card SIT](screenshots/02-builtin-credit-card-sit.jpg)

### 2. Created a custom SIT: `Lab - Employee ID`
The made-up organisation's employee IDs look like `EMP-` followed by six digits (`EMP-340474`). No built-in type covers that, so I built one.

**Sensitive info types → Create sensitive info type**
- **Name:** `Lab - Employee ID`
- **Description:** detects fake lab employee IDs in the format EMP-######. High confidence when a keyword such as "employee ID" or "badge" is within 300 characters; low confidence on the ID format alone.

**Primary element:** regular expression `Regex_Lab_EmployeeID`, with **Word match** turned on so `EMP-` isn't matched inside a longer string:

```
(?:^|[\s,;\:\(\)\[\]"'])(EMP-\d{6})(?:$|[\s,\;\:\(\)\[\]"']|\.\s|\.$)
```

![Custom SIT regex](screenshots/02-custom-sit-regex.jpg)

**Pattern 1: High confidence (85)**
- Primary element: `Regex_Lab_EmployeeID`
- Supporting element: keyword list `Keyword_Lab_EmployeeID` with `employee ID`, `employee number`, `emp ID`, `badge` (case-insensitive)
- Character proximity: 300

![High confidence pattern](screenshots/02-custom-sit-high-pattern.jpg)

**Pattern 2: Low confidence (65)**
- Primary element only: the regex, with no keywords required

![Low confidence pattern](screenshots/02-custom-sit-low-pattern.jpg)

**Recommended confidence level:** High.

![Review page](screenshots/02-custom-sit-review.jpg)

The first **Create** showed a "created" page together with a *"Our services aren't available right now"* error, and the SIT wasn't actually saved (see Troubleshooting). The second attempt worked:

![Custom SIT created](screenshots/02-custom-sit-created.jpg)

### 3. Gave the admin Content explorer access
**Settings → Roles and scopes → Role groups:** added the lab admin to **Content Explorer List Viewer** and **Content Explorer Content Viewer**. After that, Content explorer opened and showed data. I added the roles before trying it, following Microsoft's guidance that these roles are needed, so I didn't see what happens without them.

### 4. Test files
New sample files in [`sample-data/`](sample-data/) for this topic:

| File | Contents | Expected result |
|---|---|---|
| `Fake-Employee-Directory` | 6 made-up staff, each line `Employee ID: EMP-###### - badge active` | Custom SIT at **High** |
| `Control-EMP-Bin-Labels.txt` | 3 lines like `Bin EMP-971753 shelf 1`: the same ID shape, but no employee keywords | Custom SIT at **Low** only |

The plan was for the test user **daniel@blanny.us** to upload the `.docx` versions of all sample files to his OneDrive, so the explorers would have something to find. **Correction (found in Topic 5, 18:00 UTC):** the sample files were never in his OneDrive. The files uploaded at that time were unrelated, so Content explorer had nothing of mine to find. See *Final recheck*.

### 5. Tested the SITs from PowerShell
Purview's portal has a **Test** button per SIT, but it handles one file at a time. Instead I used `Test-DataClassification` in Security & Compliance PowerShell to run every sample file against the three SITs in one go:

```
pwsh ./scripts/test-sits.ps1
```

[`scripts/test-sits.ps1`](scripts/test-sits.ps1) is read-only. It lists custom SITs (to prove the new one exists) and then classifies each `.txt` file in `sample-data/`.

## Verification

### SIT test results (`Test-DataClassification`, 2026-12-04)

| File | SIT matched | Matches | Confidence levels reached |
|---|---|---|---|
| Fake-Payment-Cards | Credit Card Number | 5 | 65 / 75 / 85 |
| Fake-Employee-SSNs | U.S. Social Security Number (SSN) | 5 | 65 only |
| Fake-Employee-Directory | **Lab - Employee ID** | 6 | 65 / 75 / 85 |
| Control-EMP-Bin-Labels | **Lab - Employee ID** | 3 | **65 only** |
| False-Positive-Order-Numbers | none | 0 | none |
| Public-Newsletter | none | 0 | none |

What this shows:
- **The custom SIT works, and its confidence levels behave as designed.** The directory (IDs next to "Employee ID" and "badge") reaches High. The bin labels have the same ID shape but no keywords, so they only reach Low. A DLP rule set to High confidence would ignore the warehouse labels.
- **Negative control is clean.** The newsletter matched nothing.
- **The fake SSNs only reached Low (65).** Cause not confirmed: I didn't dig into the built-in SSN patterns. Worth knowing before Topic 5: a DLP rule for SSNs at Medium or High wouldn't fire on this file.
- **The 16-digit order numbers didn't match Credit Card Number at all.** They start with `7700`. A likely reason is that 7700 isn't a valid card issuer prefix, so the built-in SIT rejects them, but that isn't confirmed. Either way, there's no card false positive here to tune in Topic 7, so that topic will need a different test file.

| Check | Result |
|---|---|
| Custom SIT saved | ✅ SIT count went 327 → 328, and `Get-DlpSensitiveInformationType` lists `Lab - Employee ID` (recommended confidence 85) |
| Custom SIT finds IDs with context at High | ✅ 6 matches at 85 |
| Custom SIT keeps bare IDs at Low | ✅ 3 matches, 65 only |
| Built-in SITs detect the fake card numbers and SSNs | ✅ (SSNs at Low only, see above) |
| Content explorer access works | ✅ Opens after adding the Content Explorer role groups |
| Content explorer shows Daniel's uploaded files | ❌ **Didn't happen before close.** 0 items at 13:37 and 14:16 UTC (portal), and 0 at about 16:20 UTC (PowerShell, see below) |
| Activity explorer shows activity | ❌ **No.** *"To use this feature, turn on auditing"* in the portal, and `RecordCount: 0` from PowerShell at about 16:20 UTC. The audit log is off (Topic 1) |

![Content explorer before indexing](screenshots/02-content-explorer-before-index.jpg)
![Activity explorer needs audit](screenshots/02-activity-explorer-needs-audit.jpg)

### Final recheck (2026-12-04, about 16:20 UTC)
The Purview portal was returning HTTP 503 at the time, so I read both explorers from Security & Compliance PowerShell with [`scripts/finish-topics-1-2-4.ps1`](scripts/finish-topics-1-2-4.ps1):

| Check | Result |
|---|---|
| `Export-ContentExplorerData`: `Lab - Employee ID`, Credit Card Number, U.S. SSN, each in OneDrive and SharePoint | **0** for all six |
| `Export-ActivityExplorerData`, last 2 days | `RecordCount: 0` |

**What failed and why:**
- **Content explorer:** **confirmed: the sample files weren't there.** While testing Topic 5, I opened Daniel's OneDrive and found none of the sample files, only unrelated files that OneDrive showed as uploaded "4 hours ago". So 0 matches was the correct answer, not an indexing delay. The SITs themselves are proven to work on these files (see the `Test-DataClassification` results above). In Topic 5 I created `Fake-Payment-Cards.txt` in his OneDrive, which gives Content explorer something to find later.
- **Activity explorer:** **confirmed dependency.** It reads the unified audit log, which read `False` at 16:35 UTC (Topic 1, step 8).

I'm closing the topic without the explorer results. I'll recheck Content explorer during Topic 5, since DLP uses the same files, and Activity explorer once audit is working (Topic 10).

The Exchange items already in Content explorer (EU passport numbers, full names and others) were already in the tenant before this topic. They aren't from my sample files.

## Troubleshooting

| Problem | Cause | Fix |
|---|---|---|
| The first **Create** showed the SIT as created, together with *"Our services aren't available right now"*, but the SIT wasn't in the list | **Confirmed it wasn't saved:** the count stayed at 327 and PowerShell found no custom SIT. Why the service failed is unknown. | Created it again, then checked the count (328) and PowerShell. Don't trust a success page that shows an error at the same time. |
| Choosing **Word match** after typing the regex replaced my regex with a template | The Word match option fills the box with its own template | Choose Word match **first**, then paste the full regex (with the word-boundary groups) into the box |
| Content explorer shows 0 OneDrive items after Daniel's upload | **Confirmed (found later in Topic 5):** the sample files had never been uploaded to Daniel's OneDrive. Different files had been uploaded instead | Check the location itself before blaming indexing. Recheck once `Fake-Payment-Cards.txt` (created in Topic 5) has been indexed |
| Activity explorer: "turn on auditing", no data | **Confirmed dependency:** Activity explorer reads the unified audit log, which was still off at close (Topic 1, step 8) | Fix audit ingestion first (Topic 10) |
| Purview portal returned HTTP 503 during the final recheck | Microsoft-side outage | `Export-ContentExplorerData` and `Export-ActivityExplorerData` give the same data from PowerShell |
| Fake SSNs only reached Low confidence | **Unknown.** Not investigated. | Note it for DLP rule design in Topic 5 |

## Takeaways
- Build custom SITs with **two patterns**: a strict one (regex + keywords nearby) at High, and a loose one (regex only) at Low. Then let policies choose the level. The bin-label control file proves why.
- Test SITs against **both** positive and negative samples before any policy uses them. `Test-DataClassification` does a whole folder in one run.
- Check that the object really exists after a portal error. Here the portal showed "created" for a SIT that didn't exist.
- Both explorers can be read from PowerShell (`Export-ContentExplorerData`, `Export-ActivityExplorerData`), which helps when the portal is down.
- When an explorer shows nothing, open the location itself first. Here the files had never been uploaded.
- Content explorer has its own role groups, and Activity explorer depends on the audit log. Both can look "empty" for reasons unrelated to classification.
