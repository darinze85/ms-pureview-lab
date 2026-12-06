# Microsoft Purview Lab

A hands-on Microsoft Purview lab built in a Microsoft 365 E5 trial tenant. It covers data classification, sensitivity labels, DLP, retention, records, audit, eDiscovery, insider risk, DSPM, Compliance Manager and PowerShell reporting. It's a companion to my `intune-endpoint-lab` and `entra-identity-lab` repos.

Each topic file follows the same structure: **Concepts → Configuration → Verification → Troubleshooting → Takeaways**. They include what broke and how it was fixed. Anything that was built but not yet verified is marked that way.

## Status

| # | Topic | Status |
|---|---|---|
| 1 | [Portal, roles and audit](01-portal-roles-audit.md) | ✅ Closed: roles done. ❌ Audit log turned on, then went back off on its own, so no search succeeded (carried to Topic 10) |
| 2 | [Data classification](02-data-classification.md) | ✅ Closed: custom SIT built and tested. ❌ Explorers showed no sample files (files never reached OneDrive; audit off) |
| 3 | [Sensitivity labels](03-sensitivity-labels.md) | ✅ Labels published to a pilot group and tested in Word on the web (downgrade prompt open item) |
| 4 | [Container labels and auto-labeling](04-container-labels-auto-labeling.md) | ✅ Closed: site label applied to a group (guests blocked), auto-labeling policy in simulation. ❌ SharePoint side and simulation results not seen before close |
| 5 | [DLP for Exchange, SharePoint and OneDrive](05-dlp-exchange-sharepoint-onedrive.md) | ✅ Simulated, then enforced: external email with card numbers blocked, OneDrive policy tip and override with justification. ❌ Email override not verified (no Outlook policy tip) |
| 6 | Endpoint DLP | Skipped for now (will come back to it) |
| 7 | [DLP alerts and investigation](07-dlp-alerts-investigation.md) | ✅ Closed: false positive (published test card numbers) tuned with a custom SIT exception, verified before/after with a regression check. ❌ No alert to triage (audit log kept turning off) |
| 8 | [Retention labels and policies](08-retention-labels-policies.md) | 🟡 Retention label, label policy and retention policy (HR Team, retain only, no deletion) created; library default label set, and a test file was labelled on upload, edited and deleted by a member (retain-only doesn't block). Site permission fault found and fixed |
| 9 | [Records management](09-records-management.md) | 🟡 Record label (not regulatory, 1 day, disposition review) created and published; a member's edit, delete and label removal on the record were all blocked. ⏳ Disposition review after the period and background job |
| 10 | [Audit investigations](10-audit-investigations.md) | ✅ Who shared, downloaded and deleted a test file, answered from the unified audit log and exported. The Dec 4 test was never recorded (audit isn't retroactive). Portal reruns show why searches miss: run too early, or a partial ObjectId |
| 11 | [eDiscovery](11-ediscovery.md) | 🟡 Case, custodian, hold, KQL search (28 items) and export done; hold removal requested but stuck in PendingDeletion (never deployed), support case if it stays |
| 12 | [Insider Risk Management](12-insider-risk-management.md) | ✅ Data leaks policy scoped to the test user, pseudonymized; user in scope with 0 alerts, as expected for low-risk activity |
| 13 | [DSPM and AI data protection](13-dspm-ai-data-protection.md) | 🟡 Reports and all 13 recommendations reviewed, license gaps recorded; oversharing assessment on HR Team still running (up to 48 h) |
| 14 | [Compliance Manager](14-compliance-manager.md) | ✅ PCI DSS v4.0 assessment from a template, score reviewed, one action recorded as alternative implementation; score rechecked after recalculation (59%) |
| 15 | [PowerShell reporting](15-powershell-reporting.md) | ✅ Read-only CSV export of labels, label policies, DLP policies and rules from macOS (pwsh 7.7, browser sign-in), with a cleaned public copy |

## Environment

| Item | Details |
|---|---|
| Tenant | Personal Microsoft 365 lab tenant, custom domain `blanny.us` |
| Licensing | Microsoft 365 E5 (no Teams) trial |
| Admin | Dedicated lab admin account (`<admin UPN>`), with a break-glass account excluded from Conditional Access |
| Test user | `daniel@blanny.us` (standard user) |
| Devices | Windows 11 Hyper-V VM (`LAB-19995`), Autopilot-deployed, Intune-enrolled, onboarded to Defender for Endpoint |
| Admin workstation | macOS, PowerShell 7 (`pwsh`) |
| Portals | purview.microsoft.com, security.microsoft.com, Entra, Intune |

Not used: Teams DLP and Teams retention (the license has no Teams), and anything that needs Azure pay-as-you-go billing.

## Skills demonstrated
- Purview RBAC: role groups vs Entra roles, least-privilege assignment
- Unified audit log: checking the real state with Exchange Online PowerShell when the portal is unclear
- Custom sensitive information types: regex with word boundaries, keyword-list supporting evidence, and High/Low confidence patterns
- Sensitivity labels: modern label groups, content marking, encryption with org-wide Co-Author rights, label priority, pilot-scoped publishing policy
- Container (site and group) labels: turning on `EnableMIPLabels` with Microsoft Graph PowerShell, label sync, privacy, guest access and external-sharing controls
- Service-side auto-labeling in simulation mode, scoped to one site and one OneDrive, using a custom SIT
- Working around a portal outage in PowerShell: `Search-UnifiedAuditLog`, `Export-ContentExplorerData`, `Export-ActivityExplorerData`, `New-AutoSensitivityLabelPolicy`, `Set-UnifiedGroup -SensitivityLabelId`
- DLP for Exchange, SharePoint and OneDrive: scoped with sender/sharer group conditions, simulation with notifications, then enforcement with block, policy tips and override with business justification (`New-DlpCompliancePolicy`, `New-DlpComplianceRule`, `Set-DlpCompliancePolicy`)
- DLP tuning: false-positive analysis, a keyword-list SIT uploaded as a rule package (`New-DlpSensitiveInformationTypeRulePackage`), SIT exceptions on a DLP rule, before/after and regression testing
- Retention: retention labels vs retention policies, label publishing to a Microsoft 365 group, retain-only settings with no automatic deletion, preservation lock, and planning around scheduled (not instant) retention
- Records management: file plan, record vs regulatory record, staged disposition review with proof of disposition, and designing records so a tenant can still be cleaned up
- eDiscovery: case, custodian data sources, in-place hold, KQL search with statistics and unindexed items, export with item report, and the 2025 search-only PowerShell session (`New-ComplianceCase`, `New-CaseHoldPolicy`, `New-ComplianceSearch`)
- Insider Risk Management: role groups, pseudonymization, tenant-level policy indicators, a Data leaks policy scoped to one user with priority content and sequence detection, and manual activity scoring
- Data Security Posture Management (unified DSPM and DSPM for AI): posture metrics, objectives, remediation actions, licensing and pay-as-you-go gaps, and a scoped oversharing data risk assessment
- Compliance Manager: assessments from regulation templates (PCI DSS v4.0), how the score is built, and recording improvement actions with honest implementation and test status
- Read-only compliance reporting from macOS PowerShell: CSV exports of labels and DLP, with a private full copy and an automatically checked public copy
- Audit investigations: answering who shared, downloaded and deleted a file from the unified audit log with `Search-UnifiedAuditLog`, handling ingestion delay, and exporting a cleaned evidence CSV
- Testing classifiers in bulk with `Test-DataClassification` (Security & Compliance PowerShell), with positive and negative control files

*(This list grows as topics are completed.)*

## Repo layout
- `NN-topic.md`: one write-up per topic
- [`sample-data/`](sample-data/): made-up test documents (fake card numbers, fake SSNs, fake employee IDs). No real data.
- `screenshots/`: portal screenshots, with tenant identifiers removed
- `scripts/`: helper scripts, including [`scrub-check.sh`](scripts/scrub-check.sh), which blocks tenant identifiers and personal details from being committed (text files, and screenshots via macOS text recognition)

## Notes
- All sample data is invented. Fake card numbers pass a Luhn check only so that Purview's classifiers detect them.
- Tenant name, the default Microsoft-issued tenant domain, admin UPN, and tenant/object IDs are left out on purpose.
- Auto-labeling, DLP and retention are run in **simulation mode first**, before enforcement.
- Endpoint DLP testing is done only on the lab VM.
