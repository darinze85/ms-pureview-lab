# 14 – Compliance Manager

**Status:** ✅ One assessment created from a regulation template (PCI DSS v4.0), the score reviewed before and after, and one improvement action updated with an honest status and evidence notes. The score didn't move at first; after Microsoft's background recalculation it read 59% across all three assessments, and the write-up explains both.
**Date:** 2026-12-05

## Concepts

### What Compliance Manager does
Compliance Manager turns a regulation (PCI DSS, ISO 27001, NIST, GDPR…) into a checklist of **controls**, and each control into **improvement actions**: concrete things to configure or document in Microsoft 365. Tracking those actions gives a **compliance score**.

| Piece | What it is |
|---|---|
| **Regulation / template** | The standard the assessment is built from. Some are free, others are *premium*; this E5 tenant has **3** premium regulation licenses |
| **Assessment** | A template applied to a **group** and one or more **services** (here Microsoft 365) |
| **Controls** | The requirements of the regulation, for example *PCI DSS Requirement 03: Protect Stored Account Data* |
| **Improvement actions** | What your organization must do. Each has points, an implementation status, a test status and evidence |
| **Microsoft actions** | What Microsoft does as the cloud provider. Their points are already counted |

### How the score is built
**Score = your points + Microsoft-managed points**, out of the maximum for all assessments. An action earns its points only when its **test status is *Passed***. Some actions are tested automatically from tenant settings; others are manual, and someone has to update them.

### A learning tool, not a result
A high score doesn't mean you're compliant, and a low score doesn't mean you aren't. The score is a to-do list with weights. In this tenant, most of the 64% comes from controls Microsoft runs, not from anything the lab built. The value is in reading the actions, deciding which apply, and recording why.

## Starting point
All times UTC (local time was UTC−5). Purview portal: **Compliance Manager**, 14:58.

| Item | Value |
|---|---|
| Compliance score | **64%** (1,738 / 2,674 points) |
| Your points | **36 / 972** |
| Microsoft-managed points | 1,702 / 1,702 |
| Key improvement actions | 78 not completed, 2 completed |
| Points by solution | Data lifecycle 27/99, DLP 9/117, Audit 0/26, Information protection 0/36, Insider risk 0/155 |
| Assessments | *Data Protection Baseline for Microsoft 365* and *AI Baseline Assessment* (both created by Microsoft) |
| Premium regulation licenses used | 0 / 3 |

The few points the lab earned on its own come from retention (Topic 8) and DLP (Topic 5), the two areas Compliance Manager detected automatically. Labels, insider risk and audit show 0 even though the lab configured them, because those actions are manual or test settings the lab scoped to a pilot rather than to the whole tenant.

![Score before](screenshots/14-score-before.jpg)
![Assessments before](screenshots/14-assessments-before.jpg)

The Purview **home page** showed a *compliance posture* of **0%** at the same time Compliance Manager showed 64%. They're different measures. Use Compliance Manager for the score.

## Configuration

### 1. Assessment from a template
**Assessments → Add assessment.** I picked **PCI DSS v4.0** because the whole lab uses payment card data: the Credit Card Number SIT, the card DLP policy, the eDiscovery case. That makes it the regulation the lab's controls can actually be checked against.

| Step | Value |
|---|---|
| Regulation | **PCI DSS v4.0** (premium) |
| Name | `Lab - PCI DSS v4.0 (Microsoft 365)` |
| Group | Default Group (existing) |
| Services | Microsoft 365 |
| Created | 15:00 |

![Template: PCI DSS v4.0](screenshots/14-template-pci-dss-v4.jpg)
![Review before creating](screenshots/14-assessment-review.jpg)

### 2. The new assessment
| Measure | Value |
|---|---|
| Assessment actions completed | **70%** |
| Your points | **0 / 1,237** |
| Microsoft-managed points | 3,027 / 3,063 |
| Your improvement actions | 73 |

The 70% is almost entirely Microsoft's. None of the 73 customer actions was passed. They cover Entra ID (MFA, access reviews, emergency access), Defender for Endpoint, Intune, Azure WAF, audit and Purview. Several are *In progress*, picked up from other tenant settings, and many belong to other teams in a real company. That's the main lesson of the template: a regulation reaches far beyond Purview.

![Assessment progress](screenshots/14-assessment-progress.jpg)

### 3. One improvement action
I picked **Create a sensitive information type policy** (+9 points, *PCI DSS Requirement 03: Protect Stored Account Data*, Microsoft Information Protection), because the lab already has a control for it.

Microsoft's guidance asks for an **Exchange mail flow rule that applies Office 365 Message Encryption**. The lab did something different: the DLP policy `Lab DLP - Payment cards` (Topic 5) finds card numbers with the built-in **Credit Card Number** SIT in email, SharePoint and OneDrive, and blocks external sharing with an override.

![Microsoft's implementation guidance](screenshots/14-action-guidance.jpg)

**Edit details**, with notes, saved at 15:02:

| Field | Value | Why |
|---|---|---|
| Implementation status | **Alternative Implementation** | The requirement is covered, but not the way Microsoft suggests. *Implemented* would claim the mail flow rule exists |
| Implementation notes | The DLP policy, its SIT, locations, scope (pilot group) and mode, and that the encryption rule wasn't built | So an auditor can see what the control actually is |
| Test status | **Partially tested** | Topic 5 verified the email block and the OneDrive override; the email override wasn't verified, and the scope is a pilot, not every user |
| Test notes | What passed, what didn't, and the scope | Evidence for the status |
| Owner | Not assigned | The owner picker lists account names, and assigning sends email; in a one-admin lab the owner is the admin anyway |

![Implementation status and notes](screenshots/14-action-alternative-implementation.jpg)
![Test status and notes](screenshots/14-action-partially-tested.jpg)
![Saved](screenshots/14-action-saved.jpg)

## Verification

| Check | Result |
|---|---|
| Assessment created from a template | ✅ Listed under Assessments, PCI DSS v4.0, Default Group, Microsoft 365 |
| Premium license used | ✅ Purchased regulation licenses: **1 / 3** |
| Improvement action updated | ✅ *"Your action details have been saved"*; status Alternative Implementation, Partially tested |
| Score after | **64%, 1,738 / 2,674: unchanged.** Assessment points also still **0 / 1,237** |

![Assessment points after](screenshots/14-assessment-points-after.jpg)
![Score after](screenshots/14-score-after.jpg)
![Assessments after](screenshots/14-assessments-after.jpg)

### Why the score didn't move
That's the expected result. Points are awarded only when the test status is **Passed**, and I didn't mark it Passed because the control isn't fully tested or tenant-wide. Marking it Passed would have added 9 points in a minute without changing anything in the tenant. That's what "the score is a learning tool, not a result" means in practice: the number is only as honest as the statuses behind it.

The overall score also didn't include the new assessment's points right away. The score is recalculated in the background, so I recorded the starting point and rechecked later.

### Recheck after recalculation (Dec 6, 00:55 UTC)
| | Dec 5 15:02 | Dec 6 00:55 |
|---|---|---|
| Overall score | 64% (1,738 / 2,674) | **59% (13,629.7 / 22,728)** |
| Your points | | 1,161.7 / 10,167 |
| Microsoft-managed points | | 12,468 / 12,561 |
| PCI DSS v4.0 assessment | 70%, 0 of 73 of your actions | **72%, 4 of 73** of your actions, 183 of 185 Microsoft actions |
| Assessments list summary | *Complete, 0%, 0 of 0* | Correct: PCI 72%, Data Protection Baseline 62%, AI Baseline 64% |

![Overall score after recalculation](screenshots/14-score-recalculated.jpg)

What changed:
- The score **went down** once the background job had counted all three assessments. A new assessment adds many more possible points than points earned, so the percentage drops. That's normal, and it's why a score is compared over time within the same set of assessments, not across additions.
- 4 PCI actions moved to completed without anyone editing them. **Likely** Compliance Manager's automatic testing, which checks some technical actions against the tenant's configuration, picked up earlier lab work (labels, DLP, audit, retention). I didn't open each one to confirm. My manually updated action stayed *Partially tested* and earned nothing, as intended.

## Troubleshooting

| Problem | Cause | Fix |
|---|---|---|
| The Assessments list shows the new assessment as *Complete, 0%, 0 of 0*, while its own page shows 70% and 73 actions | **Confirmed** on recheck: the summary is calculated later. On Dec 6 the list read 72%, 4 of 73 | Used the assessment page as the source of truth |
| Overall score unchanged after adding a 4,300-point assessment | **Confirmed** on recheck: background recalculation. By Dec 6 00:55 the score read 59% of 22,728 points | Rechecked later (table above) |
| Clicking an improvement action did nothing in the browser pane | **Confirmed:** the portal opens actions in a new tab, which the embedded browser blocks | Opened the action's URL in the same tab |
| *Edit details* closes with the changes shown on the page but not saved | **Confirmed** by looking: the panel only stages changes; the page's **Save** stores them | Clicked **Save**; the green *saved* message confirms it |
| Purview home shows 0% compliance posture, Compliance Manager shows 64% | Not investigated: different measures | Used Compliance Manager's score |

## Exit plan
- Delete assessment `Lab - PCI DSS v4.0 (Microsoft 365)` (frees 1 of the 3 premium regulation licenses). The improvement action's status and notes go with it.
- The two baseline assessments were created by Microsoft; leave them.

## Takeaways
- Pick the template that matches the data you protect. For a lab built on card numbers, that's PCI DSS.
- Most of a new assessment's score is Microsoft's. Look at **your points**, not the headline percentage.
- *Alternative Implementation* exists for a reason: record what the control really is instead of forcing it into Microsoft's suggestion.
- Only **Passed** earns points. Don't mark something Passed to move the number; mark it Passed when the test evidence supports it.
- A regulation template covers identity, devices, network and Azure as well as Purview. It's a map for many teams, not a Purview checklist.

Not used: custom regulations, Azure and third-party services in assessments, and assigning actions to other users (one-admin lab).
