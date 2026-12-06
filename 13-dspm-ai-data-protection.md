# 13 – DSPM and AI data protection

**Status:** 🟡 Posture reports, objectives, setup tasks and all 13 remediation actions reviewed ✅. One recommendation applied: a data risk assessment for oversharing, scoped to the HR Team site ✅. ⏳ The scan takes up to 48 hours.
**Date:** 2026-12-05

## Concepts

### What DSPM is
**Data Security Posture Management (DSPM)** is Purview's dashboard for the question *"where is my sensitive data, who can reach it, and which controls are missing?"*. It pulls together classification (Topic 2), labels (3–4), DLP (5–7) and insider risk (12), shows **objectives** with metrics, and turns gaps into **remediation actions** that create the missing policies for you.

**DSPM for AI** added the same view for Copilot, agents and third-party AI apps (ChatGPT, Gemini…): what sensitive data goes into prompts, which files Copilot can reach, and policies to stop it.

### The 2026 merge
The portal shows: *"Data Security Posture Management (classic) and Data Security Posture Management for AI (classic) will be retired on November 30, 2026. All features from the classic solutions and your data are available now in the new DSPM."* I used the **new, unified DSPM**. The classic DSPM for AI page still opened in this tenant on Dec 5.

### What's licensed here and what isn't
Microsoft 365 E5 (no Teams) covers DSPM for Microsoft 365 data. The portal marks these as needing more:

| Needs | What |
|---|---|
| **Azure pay-as-you-go billing** (excluded by lab rules) | AI app activity in Edge for Business, third-party and enterprise AI apps, risky AI usage policies outside Microsoft 365 Copilot, the AI exfiltration objective |
| **A Microsoft 365 Copilot license** (not in this tenant) | All Copilot interaction metrics; DLP for Copilot processing does nothing without Copilot users |
| **Azure subscription + Defender for Cloud** | Securing Azure AI (Foundry) apps and agents |
| **ChatGPT Enterprise + Azure Key Vault** | ChatGPT Enterprise connector |
| **Security Copilot** (*"Now included with your plan"*, plus the Data Security Viewer role) | Prompts and promptbooks in DSPM; not used |
| **An app registration with credentials** | Item-level oversharing scans (source-level works without it) |

## Reports read
All times UTC (local time was UTC−5). Purview portal: **DSPM**.

### Posture
Key posture metrics for the last 30 days: *Classified and labeled assets*: no data; *Activities covered by DLP*: 0%; *Data protection alerts triaged*: 0%. Agents: 0. The zeros fit a small lab tenant whose audit log isn't recording events (Topic 10); DSPM's activity numbers come from the same audit data.

![DSPM posture](screenshots/13-dspm-posture.jpg)

### Objectives
| Objective | State in this tenant |
|---|---|
| Prevent data exposure in Microsoft 365 Copilot interactions | 0 interactions (no Copilot licenses) |
| Prevent oversharing of sensitive data | No data yet. **This is the one I acted on** |
| Prevent exfiltration to risky destinations | "No actions are required right now" (no files to USB or personal email recorded) |
| Discover sensitive data in your organization | No data |
| Prevent exfiltration to unsanctioned AI apps | Needs pay-as-you-go billing and AI collection policies |

![DSPM objectives](screenshots/13-dspm-objectives.jpg)

### Setup tasks
9 tasks: **2 completed** (*Activate Microsoft Purview Audit*, *Protect your data with sensitivity labels*), 7 not started: the browser extension, device onboarding, AI interaction capture for Copilot and enterprise AI apps, extended AI insights, and pay-as-you-go billing.

The audit task shows as completed, like PowerShell's audit setting, even though no events reach the audit log (Topic 10). A completed setup task doesn't mean data is flowing.

![DSPM setup tasks](screenshots/13-dspm-setup-tasks.jpg)

### Remediation actions: all 13 reviewed
![Remediation actions](screenshots/13-dspm-remediation-actions.jpg)

| Recommendation | What it would do | Decision |
|---|---|---|
| Copilot + PC Recall – set up Endpoint DLP | Endpoint DLP for Recall on Copilot+ PCs | Skipped: no Copilot+ PCs; Endpoint DLP is Topic 6, VM only |
| Fortify your data security | Creates 3 DLP policies for **all users**, using Adaptive Protection; 2 of them need **pay-as-you-go** | Skipped: tenant-wide, pay-as-you-go, and turns on Adaptive Protection |
| Detect unethical behavior in AI apps | A Communication Compliance policy for **all users** on Copilot prompts; other AI apps need pay-as-you-go | Skipped: no Copilot; tenant-wide |
| Guided assistance to AI regulations | Points to Compliance Manager improvement actions | Covered in Topic 14 |
| Protect sensitive data referenced in Copilot and agent responses | **Data risk assessment** to find oversharing and unlabeled files | **Applied** (below) |
| Discover and govern ChatGPT Enterprise interactions | Data Map connector, Key Vault, ChatGPT Enterprise with SSO | Skipped: needs Azure and ChatGPT Enterprise |
| Protect items from Microsoft 365 Copilot processing | DLP policy that blocks Copilot from labeled items | Skipped: no Copilot users to protect |
| Detect risky interactions in AI apps | Insider risk *Risky AI usage* policy, pay-as-you-go beyond Copilot | Skipped: pay-as-you-go; Topic 12 already covers insider risk |
| Use Copilot and agents to improve your posture | Security Copilot in DSPM, needs the Data Security Viewer role | Skipped: optional, adds role and capacity questions |
| Secure data in Azure AI apps and agents | Defender for Cloud AI workloads on an Azure subscription | Skipped: needs Azure |
| Safeguard sensitive data in Microsoft 365 Copilot interactions | DLP for Copilot | **Already actioned by "Microsoft Corporation" on Nov 14, 2026.** Microsoft created the *Default DLP policy – Protect sensitive M365 Copilot interactions* on its own (it was listed among the DLP policies in Topic 12's trigger step) |
| Discover sensitive data | Link to the discovery objective | Read only |
| Prevent oversharing of sensitive data | Link to the oversharing objective | Same goal as the applied action |

![Fortify your data security: tenant-wide policies, two marked pay-as-you-go](screenshots/13-rec-fortify-payg.jpg)

## Configuration: the applied recommendation
**Recommendation:** *Protect sensitive data referenced in Copilot and agent responses*, which leads to the *Prevent oversharing of sensitive data* remediation plan. Its first step is a data risk assessment.

I chose it because it is **read-only** (it scans and reports, enforces nothing), it can be **scoped to one site**, and it needs no extra license. Even without Copilot, oversharing is the risk Copilot would expose, so it's the right first fix.

**DSPM → Discover → Data risk assessments → Create custom assessment**, created at 14:54:

| Setting | Value |
|---|---|
| Name | `Lab - Oversharing (HR Team)` |
| Scan level | **Source-level** (always on). Item-level was unavailable: *"Item-level scan not setup. Create or update your app credentials"*; that needs an app registration, which I didn't create |
| Data sources | **SharePoint, specific sites: HR Team only**; OneDrive not included |
| Run | Save and run; *"Scanning the data can take up to 48 hours"* |

![Data sources: HR Team only](screenshots/13-assessment-data-sources.jpg)
![Review before running](screenshots/13-assessment-review.jpg)
![Assessment in progress](screenshots/13-assessment-in-progress.jpg)

## Verification

| Check | Result |
|---|---|
| Posture, objectives, setup tasks and remediation actions read | ✅ |
| Recommendations needing a license or billing I don't have recorded | ✅ Table above |
| One recommendation applied | ✅ Custom assessment created, status **In progress** |
| Assessment results | ⏳ Dec 6 00:55 UTC (about 10 hours in): still *In progress, 0 sources completed*, 0 overshared items so far. The tenant's **default** assessment (top 100 sites, last 30 days) says its first results are due **Dec 9** |

## Troubleshooting

| Problem | Cause | Fix |
|---|---|---|
| Classic DSPM for AI listed *Activate Microsoft Purview Audit* as a to-do, while the new DSPM marked it completed | Not investigated: the classic page shows its getting-started cards whatever the status | Used the new DSPM's Setup tasks as the source of truth (and PowerShell, Topic 1) |
| Page shows *Item-level scan not setup: create or update your app credentials* | **Confirmed** by the page: item-level remediation needs an app registration with its own credentials | Not set up: it needs admin consent for an app, which the lab rules avoid. Site-level results don't need it |
| *Go to assessments* opened the objectives page, not the assessment list | Not investigated | Opened the remediation plan, then *Create custom assessment* |
| Item-level scan unavailable | **Confirmed** by the portal: needs app credentials | Ran source-level only; app registration not created |
| The site picker lists full SharePoint URLs | **Confirmed:** that's the picker | Not screenshotted (the URLs contain the tenant name) |
| Most metrics show 0 or *No data* | **Likely** a small lab tenant plus an audit log that isn't recording events (Topic 10) | Recorded; doesn't block reading the recommendations |

## Exit plan
- Delete the custom assessment `Lab - Oversharing (HR Team)` (results expire on their own; delete before deleting HR Team).
- Microsoft's own *Default DLP policy – Protect sensitive M365 Copilot interactions* was created by Microsoft, not by this lab, so it's not lab cleanup.

## Takeaways
- DSPM is where the earlier topics show up as posture: labels, DLP and insider risk become metrics and gaps.
- Read every recommendation before clicking *Create policies*. Several create **tenant-wide** policies, turn on Adaptive Protection, or start **pay-as-you-go** billing.
- Microsoft can turn on defaults by itself (the Copilot DLP policy), so review what exists before building.
- Start with read-only actions such as an oversharing assessment on one site, then act on the results.
- A "completed" setup task isn't proof that data is flowing; check the data itself.

Not used: anything that needs Azure pay-as-you-go billing or an Azure subscription, Microsoft 365 Copilot (not licensed), Teams, and Security Copilot.
