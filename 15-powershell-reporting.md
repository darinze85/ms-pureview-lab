# 15 – PowerShell reporting (read-only CSV export)

**Status:** ✅ Sensitivity labels, label policies, DLP policies and DLP rules exported to CSV from the Mac with Security & Compliance PowerShell. Read-only (`Get-*` cmdlets only). Sign-in method and installation issues recorded.
**Date:** 2026-12-05

## Why report from PowerShell
The portal shows one policy at a time, and in this lab its policy panels sometimes never finished loading (Topic 5). A script gives the **whole configuration in one file**: easy to diff before and after a change, to attach to a change request, or to hand to an auditor. It's also repeatable, so the report reads the same way every time.

The script only uses `Get-*` cmdlets. A reporting account needs nothing more than a read role (for example *Compliance Administrator* read access or *View-Only DLP Compliance Management*); no write permission is needed.

## Environment and installation

| Item | Value |
|---|---|
| Machine | Mac, Apple silicon (arm64), macOS 27.2.1 |
| PowerShell | **7.7.0** from Homebrew |
| Module | **ExchangeOnlineManagement 3.11.1** from the PowerShell Gallery, installed for the current user only |
| Endpoint | Security & Compliance PowerShell (`Connect-IPPSSession`) |

### Installation issues (from the lab's first day, Topic 1)
| Problem | Cause | Fix |
|---|---|---|
| `brew install --cask powershell`: *"Cask 'powershell' is unavailable: No Cask with this name exists"* | **Confirmed:** Homebrew no longer has a stable `powershell` **cask**; only `powershell@preview` is listed as a cask | `brew install powershell` (the **formula**) installed stable 7.7.0. The preview build was already on the Mac and was left alone |
| `Install-Module` asks to confirm an untrusted repository | **Confirmed:** PSGallery is untrusted by default | `Set-PSRepository PSGallery -InstallationPolicy Trusted`, then `Install-Module ExchangeOnlineManagement -Scope CurrentUser` (no `sudo` needed) |

## Sign-in method
**Interactive browser sign-in**, delegated, as the lab admin. `Connect-IPPSSession` opens the default browser to the Microsoft sign-in page; the admin signs in there (with MFA) and the browser hands the token back to PowerShell. No password or secret is stored in the script or on disk by the script.

What the session reported (`Get-ConnectionInformation`, logged by the script):

```
Connection: state Connected | certificate auth False | token status Active
endpoint host nam13b.ps.compliance.protection.outlook.com
```

| Option | Used? | Why |
|---|---|---|
| Interactive browser (delegated) | ✅ | One admin, run by hand; MFA and Conditional Access apply |
| Device code (`-Device`) | No | Useful on a machine without a browser; not needed here |
| Certificate-based app-only (`-AppId -CertificateThumbprint -Organization`) | No | The right choice for a **scheduled** report. It needs an app registration with Exchange.ManageAsApp and a role, which the lab rules avoid (no admin consent) |

## The script
[`scripts/export-labels-dlp.ps1`](scripts/export-labels-dlp.ps1). Run with:
```
pwsh ./scripts/export-labels-dlp.ps1
```

| Report | Cmdlet | Rows |
|---|---|---|
| Sensitivity labels | `Get-Label` | 17 |
| Label policies | `Get-LabelPolicy` | 3 |
| DLP policies | `Get-DlpCompliancePolicy` | 5 |
| DLP rules | `Get-DlpComplianceRule` | 7 |

It writes **two sets** of CSVs:

| Folder | Contents | In the repo? |
|---|---|---|
| `private/exports/` | Every property the cmdlets return, including GUIDs, the tenant's Microsoft-issued domain and account names | No (git-ignored) |
| [`exports/`](exports/) | Chosen columns only, with the tenant domain, SharePoint URLs, IDs and any address outside blanny.us replaced | Yes |

After writing, the script scans `exports/` for anything tenant-specific and prints the result: *"Publishable CSVs checked: no tenant domain, SharePoint URL, Gmail address or GUID found."* A full export is configuration data about a real tenant, so it's handled like any other sensitive file: the complete version stays private.

Run: 15:07:59 to 15:30:31 UTC, including the wait for the browser sign-in. After sign-in, each `Get-*` report took roughly a minute.

## What the report shows
- [`sensitivity-labels.csv`](exports/sensitivity-labels.csv): Microsoft's 12 default labels (created with the tenant on Nov 14) and the 5 lab labels from Topics 3 and 4, with priority, parent group, scope (*File, Email* vs *Site, UnifiedGroup*) and actions (`applycontentmarking`, `encrypt`, `protectgroup`, `protectsite`).
- [`label-policies.csv`](exports/label-policies.csv): the default *Global sensitivity label policy* and the two lab policies, both scoped to **PV-Label-Pilot**.
- [`dlp-policies.csv`](exports/dlp-policies.csv): 4 default policies and `Lab DLP - Payment cards` (mode **Enable**, senders in PV-Label-Pilot, HR Team site, OneDrive).
- [`dlp-rules.csv`](exports/dlp-rules.csv): 7 rules. The lab rule *Cards shared outside the organization* reads back as Credit Card Number, `NotInOrganization`, **BlockAccess True / PerUser**, override **WithJustification**, severity **Medium**, and **HasException True** (the Topic 7 tuning). The Microsoft-created Copilot rule lists about 100 sensitive info types.

This matches what the earlier topics configured, so the report also works as a final readback of Topics 3, 4, 5 and 7.

## Troubleshooting

| Problem | Cause | Fix |
|---|---|---|
| The first draft didn't parse: *"Missing statement block after 'clean'"* | **Confirmed:** `clean` is a reserved block name since PowerShell 7.3, so a function named `Clean` breaks the parser | Renamed the function `Hide-TenantInfo`. Checked every script with the PowerShell parser before running |
| *"Parameter 'NoTypeInformation' is obsolete"* warnings | **Confirmed:** PowerShell 7 never writes type information, so the switch does nothing | Removed it |
| *"Force Validate not set"* warnings | Not investigated: printed by the module around `Get-LabelPolicy`; nothing failed | Ignored |
| DLP sender group came out as JSON text (`{"PrimarySmtpAddress":…}`) | **Confirmed** by reading the CSV: `ExchangeSenderMemberOf` returns JSON strings | The script now keeps only `DisplayName`. This run's public CSV was corrected the same way from the private copy |
| The default label policy listed label GUIDs, the lab policies listed names | **Confirmed** by reading the CSV: `Labels` holds whatever the policy was created with | The script now maps every entry to *Group/Label* names. This run's public CSV was corrected from the private copy |
| Every policy showed `DistributionStatus` **Pending** in the bulk export. Minutes later, asking for each policy by name returned **Success** for the label, retention and record policies, but still **Pending** for the DLP and auto-labeling policies | **Likely:** the bulk list doesn't return live distribution status, and DLP and auto-labeling report it differently. Not confirmed | Don't report distribution from a bulk `Get-*`; check per policy, with `-DistributionDetail` where the cmdlet has it |
| Each report took about a minute | **Likely** the Security & Compliance endpoint is slow per call; not measured per cmdlet | Run reports in the background, or app-only on a schedule |

## Exit plan
Nothing was created in the tenant. Delete `private/exports/` from the Mac when the lab ends.

## Takeaways
- Reporting should be read-only by design: `Get-*` only, and the least role that can read.
- Keep two outputs: the complete export private, and a reviewed, cleaned copy for sharing. Check the shared copy automatically before it leaves the machine.
- PowerShell returns some properties as JSON text or as GUIDs. Read the CSV before trusting it.
- Don't read distribution status from a bulk list; ask per policy.
- For an unattended monthly report, use certificate-based app-only auth, not a person's interactive sign-in.
