# 04 – Container labels and auto-labeling

**Status:** 🟡 In progress: container labels turned on, site label and its policy built ✅; applying the label to HR Team and the auto-labeling simulation are waiting on policy sync and the audit log (see Verification)
**Date:** 2026-12-04

## Concepts

### Two kinds of label
The labels from Topic 3 protect **items**: a document or an email. A **container label** protects the *place* the items live: a Microsoft 365 group, a team or a SharePoint site. It's the same kind of object in Purview, just with a different scope (**Groups & sites**) and different settings:

| | Item label (Topic 3) | Container label (this topic) |
|---|---|---|
| Applied to | Files, emails, meetings | Microsoft 365 groups, teams, SharePoint sites |
| Typical settings | Encryption, header/footer/watermark | Privacy (public/private), guest access, external sharing, Conditional Access |
| Flows down to the files? | n/a | **No.** Labelling a site doesn't label the files in it. Microsoft says this on the label's settings page too |

### Container labels have to be turned on first
Until they're turned on, the **Groups & sites** scope is greyed out (that's what I saw in Topic 3). Turning them on takes two steps, both done once per tenant:
1. In **Entra ID**, set the Microsoft 365 group setting `EnableMIPLabels` to `True` (Graph or Graph PowerShell; there's no portal switch for it).
2. In **Security & Compliance PowerShell**, run `Execute-AzureAdLabelSync`, which pushes the label list to Entra ID so groups and sites can use it.

### Auto-labeling: client-side vs service-side
- **Client-side** auto-labeling is a setting on the label itself. Office apps recommend or apply it while someone is editing.
- **Service-side** auto-labeling is a separate **auto-labeling policy**. Purview scans files at rest in SharePoint and OneDrive (and emails in transit), with nobody needing to open anything. That's what this topic builds.

Service-side policies start in **simulation**: Purview finds the files it *would* label so you can review them before anything changes. Labels are only applied after you turn the policy on.

## Configuration

### 1. Turned on container labels
[`scripts/enable-container-labels.ps1`](scripts/enable-container-labels.ps1) reads the Entra group settings first and only changes `EnableMIPLabels` if it isn't already `True`, then runs the label sync. It needs the `Directory.ReadWrite.All` Graph scope. At the consent prompt I left **"Consent on behalf of your organization" unticked**.

| Step | Result |
|---|---|
| Entra group settings | **No `Group.Unified` settings object existed yet**, so the script created one from Microsoft's template: `EnableMIPLabels = True`, and every other setting at the template's default value |
| `EnableMIPLabels` after | `True` |
| `Execute-AzureAdLabelSync` | Ran OK at 14:25 UTC |

Within a few minutes, the label wizard in Purview showed a **Groups & sites** step and the scope could be ticked.

### 2. Site label: `Lab Site - Internal Only`
**Sensitivity labels → Create → Label**:

| Setting | Value |
|---|---|
| Scope | **Groups & sites** only (Files, Emails and Meetings unticked) |
| Privacy | **Private**: only owners and members can get in, and only owners can add members |
| External user access | **Off**: owners can't add guests to the group |
| External sharing from labeled SharePoint sites | **Only people in your organization** |
| Conditional Access (unmanaged devices / authentication context) | Not used. Any new CA work in this tenant has to be report-only first, so I left it out of this label |
| Priority | 16 (new labels go to the top) |

![Scope: Groups & sites only](screenshots/04-site-label-scope.jpg)
![Privacy and guest access](screenshots/04-site-label-privacy.jpg)
![External sharing](screenshots/04-site-label-sharing.jpg)
![Site label review](screenshots/04-site-label-review.jpg)

Microsoft's default **Public** label already had the Site and UnifiedGroup scopes, so container scoping was already there for that one label, even though it couldn't be used until step 1.

### 3. Target site: HR Team
The SharePoint lab's **HR Team** site still exists. It's a team site connected to a Microsoft 365 group. Before labelling, in **SharePoint admin center → Active sites → HR Team → Settings**:

| Setting | Before |
|---|---|
| Privacy | Private |
| External file sharing | **New and existing guests** |
| Sensitivity label | None (shown as text, with no option to choose a label) |

![HR Team before the label](screenshots/04-hrteam-before.jpg)

Applying the label should change external sharing to *Only people in your organization* and block guests from being added to the group.

### 4. Published the site label: `Lab Site Label Policy`
A site label is published like any other label. I made a separate small policy so the Topic 3 pilot policy stays unchanged:

| Setting | Value |
|---|---|
| Labels | Lab Site - Internal Only |
| Users and groups | **PV-Label-Pilot** (Daniel) and the **lab admin** (who applies it to the site) |
| Policy settings | All off: no justification, no mandatory labelling |
| Default label for sites and groups | None (so new sites aren't labelled automatically) |
| Created | 14:33 UTC |

![Policy scope (admin account redacted)](screenshots/04-site-policy-scope.jpg)
![Site policy review](screenshots/04-site-policy-review.jpg)

### 5. Auto-labeling policy in simulation: `Lab Auto-label - Employee ID`
**Information Protection → Policies → Auto-labeling policies → Create auto-labeling policy → Automatically apply labels only → Custom → Custom policy**:

| Setting | Value |
|---|---|
| Label to apply | **Lab Confidential/Standard** (header only, no encryption, so a mistake is easy to undo) |
| Locations | SharePoint: **HR Team** only. OneDrive: **Daniel** only. Exchange off |
| Rule | *Content contains* → `Lab - Employee ID` (the custom SIT from Topic 2), **High confidence**, 1 or more instances |
| Override existing labels | Off: labels people applied by hand stay |
| Mode | **Run policy in simulation mode**. "Automatically turn on policy if not modified after 7 days" left **unticked** |

![Locations](screenshots/04-autolabel-locations.jpg)
![OneDrive scope: Daniel only](screenshots/04-autolabel-onedrive-scope.jpg)
![Rule](screenshots/04-autolabel-rule.jpg)
![Simulation mode](screenshots/04-autolabel-simulation-mode.jpg)
![Review](screenshots/04-autolabel-review.jpg)

From the Topic 2 tests, I expect the simulation to match `Fake-Employee-Directory` (High) but **not** `Control-EMP-Bin-Labels` (Low only).

**Create policy failed** (see Troubleshooting):

![Blocked: audit log off](screenshots/04-autolabel-blocked-audit-off.jpg)

## Verification

Checked with [`scripts/check-topic4.ps1`](scripts/check-topic4.ps1) (read-only) at 14:43 UTC:

| Check | Result |
|---|---|
| Container labels turned on | ✅ `EnableMIPLabels = True`; Groups & sites step available in the label wizard |
| Site label exists with the right scope | ✅ `Get-Label`: priority 16, scope `Site, UnifiedGroup`, actions `protectgroup, protectsite` |
| Site label policy targets the pilot group and the admin | ✅ `Get-LabelPolicy`: label `Lab Site - Internal Only`, group location `PV-Label-Pilot`, 1 user location. `DistributionStatus : Pending` |
| Label applied to HR Team; sharing changes to org-only | ⏳ **Not yet.** Waiting for the policy to reach SharePoint |
| Guests can't be added to the HR Team group | ⏳ Not tested yet |
| Auto-labeling simulation created | ❌ **Not yet.** Blocked by the audit log (see Troubleshooting). `Get-AutoSensitivityLabelPolicy` finds no policy |
| Simulation matches the directory file but not the bin labels | ⏳ Waiting on the simulation |

## Troubleshooting

| Problem | Cause | Fix |
|---|---|---|
| **Create policy** for the auto-labeling policy failed with *"UnifiedAuditLogDisabledException … Please make sure audit log search is turned on"* | **Confirmed dependency:** service-side auto-labeling needs the unified audit log, which was still off from Topic 1 | Get audit turned on first (Topic 1). It finally went `True` at 14:43 UTC |
| Still the same error at about 14:47 UTC, although Exchange already reported `UnifiedAuditLogIngestionEnabled = True` | **Likely propagation delay, not confirmed.** The audit change warned it could take up to 60 minutes, and the Purview Audit page also hadn't caught up | Retry after 15:30 UTC |
| HR Team's **Sensitivity label** in SharePoint admin center was plain text ("None") with no option to pick a label | **Not confirmed.** At that point the site label existed but wasn't published to anyone, and container labels had been turned on only minutes earlier. Either could explain it | Published the label to the admin, then recheck after the policy syncs |
| `Disconnect-MgGraph` printed *"Failed to clear the persisted MSAL token cache … authority … must be in a well-formed URI format"* | **Not investigated.** The setting had already been saved and read back as `True` | None needed. It appeared after the work finished |

## Takeaways
- Container labels need a tenant-level switch in **Entra** (`EnableMIPLabels`) plus a label sync. Until then, the Groups & sites scope is greyed out with no obvious explanation.
- Here the tenant had **no Entra group settings object at all**, so turning on one setting created the object. Check that before writing a script that only updates an existing one.
- A site label controls the container (privacy, guests, sharing). It doesn't label the files inside.
- Service-side auto-labeling can't even be **created** while the unified audit log is off. That's a third Purview feature in this lab that depends on Topic 1 (after Activity explorer and audit search).
- Simulate with a low-impact label (header only) and narrow locations first.
