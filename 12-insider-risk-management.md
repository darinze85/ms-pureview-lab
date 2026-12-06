# 12 – Insider Risk Management

**Status:** ✅ Configured and in scope. A Data leaks policy scoped to the test user only, with pseudonymization on, and activity scoring started for him. On Dec 6 he appears on the Users tab (pseudonymized, severity *None*) with **0 alerts**, which is the expected result for the low-risk test activity he did (see below).
**Date:** 2026-12-05

## Concepts

### What insider risk management does
It watches what people **do** with data (download, share, email out, remove labels) and gives each user a **risk score**. When the score passes a threshold, it raises an **alert** for an analyst to triage, and an analyst can escalate it to a **case**. It doesn't block anything; that's DLP's job. DLP stops one risky action; insider risk shows a pattern across many.

| Piece | What it is | In this lab |
|---|---|---|
| **Policy template** | The scenario: data theft by departing users, data leaks, security policy violations, risky AI use… | **Data leaks** |
| **Triggering event** | What has to happen before a user is scored at all | Exfiltration activity above built-in thresholds |
| **Indicators** | The activities that add to the score | 7 Office indicators |
| **Priority content** | Content that raises the score when involved | Credit Card Number SIT |
| **Sequences** | Several steps in a row within 7 days, for example *download, then exfiltrate* | 3 defaults |
| **Alerts and cases** | What an analyst reviews | Not yet |

### Privacy by design
**Pseudonymization** is on by default: analysts see names like *AnonyIS8-988* instead of real names until someone with the right role reveals them. That protects employees from snap judgments and keeps investigations need-to-know. The brief asked for it on; it already was, so there was nothing to change.

### Roles
The portal said: *"You currently aren't assigned to a role group that allows you to view alerts."* Being a global admin isn't enough. Insider risk has its own role groups: **Insider Risk Management** (everything), **Admins** (settings and policies), **Analysts** (alerts), **Investigators** (cases and content), and **Auditors** (the audit log). In a real deployment these are split; in a one-admin lab I used the full group.

## Configuration
All times UTC (local time was UTC−5). Purview portal: **Insider Risk Management**.

### 1. Role
[`scripts/irm-role.ps1`](scripts/irm-role.ps1) added the lab admin to the **Insider Risk Management** role group at 14:22. Within minutes the portal showed the role-only pages (**Audit log**, **Agents**) in the navigation.

### 2. Settings
**Settings → Privacy:** *Show pseudonymized versions of usernames* was already selected (the default).

![Privacy: pseudonymized usernames](screenshots/12-privacy-pseudonymized.jpg)

**Settings → Policy indicators:** every indicator was **off**. A policy can only use indicators turned on here. I turned on these Office indicators, which match what the DLP topics did, at 14:20:

| Indicator | Why |
|---|---|
| Sharing SharePoint files with people outside the organization | External sharing (Topic 5) |
| Downloading content from SharePoint | Download before exfiltration |
| Downloading content from OneDrive | Same, from OneDrive |
| Downgrading sensitivity labels applied to files | Lowering a label before sending (Topic 3 labels) |
| Removing sensitivity labels from files | Same |
| Sending email with attachments to recipients outside the organization | The DLP test emails |
| Sending email with attachments to free public domains | Webmail, a classic leak path |

Not turned on:
- **Teams** indicators: no Teams in this license.
- **Device** and **Defender for Endpoint** indicators: Endpoint DLP (Topic 6) isn't set up yet.
- **Cloud storage, cloud service, generative AI and Fabric** indicators: the portal says these *"have switched to our pay-as-you-go billing model"* and need an Azure subscription, which the lab rules exclude.

![Office indicators turned on](screenshots/12-policy-indicators-office.jpg)

### 3. Policy: `Lab - Data leaks (Daniel)`
**Policies → Create policy → Custom policy** (a *quick policy* covers all users, and the brief says the test user only). Created at about 14:27.

| Step | Setting |
|---|---|
| Template | **Data leaks**. Its prerequisite, a DLP policy, already showed as met from Topic 5 |
| Users | **Specific users: daniel@blanny.us only**; no groups or adaptive scopes; no exclusions |
| Priority content | Sensitive info types: **Credit Card Number** (sites, labels, extensions and classifiers left out) |
| Scoring | Alerts for **all** activity, not only priority content (so a quiet lab has a better chance of a signal) |
| Triggering event | **User performs an exfiltration activity**, built-in thresholds: SharePoint download, email with attachments outside the organization, email to free public domains |
| Indicators | 7 of 103 (the Office indicators above) |
| Sequence detection | Defaults: download then exfiltrate; downgrade or remove label then exfiltrate; downgrade or remove label, download, then exfiltrate |
| Indicator thresholds | Thresholds provided by Microsoft |

![Template: Data leaks](screenshots/12-template-data-leaks.jpg)
![Scope: the test user only](screenshots/12-scope-daniel-only.jpg)
![Triggering event: exfiltration activity](screenshots/12-triggering-event.jpg)
![Indicators: 7 of 103](screenshots/12-policy-indicators-7-of-103.jpg)
![Review before submitting](screenshots/12-policy-review.jpg)
![Policy created](screenshots/12-policy-created.jpg)

**Why not the DLP trigger?** The other trigger, *User matches a DLP policy*, needs the DLP policy to generate **High** severity incident reports. Topic 5's rule reports at **Medium**. Changing Topic 5 to make Topic 12 work would have changed a finished, documented policy, so I used the exfiltration trigger instead.

### 4. Start scoring without waiting for a trigger
**Policies → Start scoring activity for users** at 14:29: user **Daniel Arinze**, **5 days** (the minimum), reason *"Lab test: score the test user's activity without waiting for a trigger"*. This is the feature an investigator uses when HR or a manager raises a concern before any trigger fires.

![Scoring started for the test user](screenshots/12-scoring-started.jpg)

## Verification

| Check | Result |
|---|---|
| Policy exists, Data leaks template, scoped to the test user only | ✅ Policies list: 1 policy, healthy |
| Pseudonymization on | ✅ Settings → Privacy |
| Indicators saved | ✅ Still ticked after reloading the settings page |
| Activity scoring started for the test user | ✅ "Scoring activity for 1 user", 5 days |
| Admin can review alerts | ✅ Added to the role group; the role-only pages appeared |
| Test user appears on the Users tab | ✅ Dec 6 00:50 UTC: 1 user, shown as `#Anonymized#…`, policy *Lab - Data leaks (Daniel)*, severity None |
| Signals or an alert | ✅ 0 alerts, as expected: see *Why no alert* below |

![Users tab: the test user in scope, pseudonymized, no alerts](screenshots/12-irm-users-in-scope.jpg)

### Policy health
Right after creation the policy showed **1 recommendation**: *"Sequence trigger required indicators are not selected"*. It lists sequences such as *archive, then exfiltrate* and *download from third-party site, then exfiltrate*, whose indicators aren't turned on. The wizard had greyed those sequences out and shown only 3 as ticked, so the policy saved more sequences than the wizard showed.

![Policy health recommendation](screenshots/12-policy-health-recommendation.jpg)

## Troubleshooting

| Problem | Cause | Fix |
|---|---|---|
| A "Client Error" on first opening Insider Risk Management: *ManagementObjectNotFoundException … IRM_Tenant_Setting … couldn't be found* | **Likely** first use: the tenant's insider risk settings object doesn't exist until settings are saved once. Not confirmed | Dismissed it; saving the indicator settings worked. Not screenshotted (it shows the tenant's internal domain) |
| *"You currently aren't assigned to a role group that allows you to view alerts"* | **Confirmed:** insider risk uses its own role groups; global admin isn't enough | Added the admin to Insider Risk Management (`irm-role.ps1`). The banner can take a while to clear |
| Every policy indicator was off | **Confirmed** by looking: indicators are opt-in at tenant level | Turned on 7 Office indicators in Settings before building the policy |
| DLP trigger wasn't usable | **Confirmed** by the wizard text: it needs a DLP policy with **High** severity incident reports; Topic 5 reports Medium | Used the exfiltration trigger instead |
| Cloud, AI and Fabric indicators unavailable | **Confirmed** by the portal: pay-as-you-go billing | Skipped, per lab rules |
| Policy health: sequence indicators not selected | Not investigated: the wizard showed 3 sequences, the health check lists more | Recorded. Fix by editing the policy's sequences or turning on the indicators |
| Clicking a radio button through its accessibility reference didn't select it | Not investigated | Clicked it by position instead |

## Why no alert
Insider risk reads activity from the **unified audit log**. When this topic was built (Dec 4) the log wasn't recording; by Dec 5 it was (Topic 10). Since then the test user's activity was one internal share, one download and one delete of a one-line file. That's ordinary behavior: nothing left the organization, nothing was labeled or sensitive, and there was no burst of downloads. A Data leaks policy is built to stay quiet on that, so **severity None and 0 alerts is the correct result**, not a fault.

To make it alert in a lab, you'd need activity that looks like exfiltration: many downloads in a short time, sharing labeled or sensitive files outside the organization, or a DLP match at **High** severity as the trigger (Topic 5's policy reports Medium).

## Exit plan
- Delete policy `Lab - Data leaks (Daniel)` (scoring for Daniel ends on its own after 5 days, on 2026-12-10).
- Turn the 7 Office indicators back off if the tenant is kept.
- Remove the lab admin from the **Insider Risk Management** role group.

## Takeaways
- Insider risk watches patterns and scores people; DLP blocks single actions. They work together: a DLP match can be the trigger.
- Turn on indicators in Settings **before** building policies; a fresh tenant has none.
- Pseudonymization should stay on. Analysts judge the behavior first, and the person only when it's warranted.
- Scope a first policy to a pilot user or group, and use *Start scoring activity* to test without waiting for a trigger.
- No audit, no insider risk. Check the audit pipeline before expecting alerts.
- Zero alerts on ordinary activity is the policy working. Test with activity that actually looks risky.

Not used: Teams indicators (no Teams), device and endpoint indicators (Topic 6 not done yet), analytics (an optional tenant-wide scan; not needed for one test user), and anything that needs Azure pay-as-you-go billing.
