# 05 – DLP for Exchange, SharePoint and OneDrive

**Status:** ✅ Done: simulated, then enforced. Email blocked ✅, OneDrive policy tip and override with justification ✅. ❌ Email override not verified (no policy tip in Outlook on the web)
**Date:** 2026-12-04

## Concepts

### What a DLP policy is made of
- **Locations:** where the policy looks (Exchange email, SharePoint sites, OneDrive accounts, devices, and so on), and who or what it's scoped to.
- **Rules:** *conditions* (for example "content contains a credit card number at High confidence" and "shared with people outside the organization") and *actions* (block, notify, let the user override).
- **Mode:** *simulation* (records matches, optionally shows policy tips, blocks nothing) or *on* (enforces the actions).

### Policy tips and overrides
A **policy tip** is the banner a user sees in Outlook, OneDrive or SharePoint when their content matches a rule. An **override** lets them proceed anyway, optionally only after typing a **business justification**, which is recorded. That's the usual middle ground between "block everything" and "only notify".

### Several policies can match the same item
When more than one policy matches, Purview applies the most restrictive action. That matters here because the tenant already has a Microsoft default policy that looks for credit card numbers (see step 1).

## Configuration

### 1. Checked the existing DLP policies first
The portal's policy details panel kept loading forever, so I listed every policy and rule from Security & Compliance PowerShell with [`scripts/check-dlp.ps1`](scripts/check-dlp.ps1) (read-only):

| Policy | Mode | What it does with card numbers |
|---|---|---|
| Default DLP policy - Protect sensitive M365 Copilot interactions | Test with notifications | Many SITs including Credit Card Number; applies to Copilot interactions. Not relevant to email and file sharing |
| **Default Office 365 DLP policy** | **On** | Two rules, **1–9** and **10 or more** credit card numbers (High), **shared externally**. Actions: **notify only** (owner, last modifier, site admin). It never blocks |
| Default policy for Teams | On | Credit Card Number, incident report. Teams isn't licensed here |
| Default policy for devices | On | Credit Card Number for Endpoint DLP (relevant to Topic 6) |

So the default Office 365 policy already notices card numbers going out, but only tells the owner. My policy adds the **block with override** on a narrow scope. I left the default policies as they are.

### 2. Created the policy: `Lab DLP - Payment cards`
Created with [`scripts/create-dlp-policy.ps1`](scripts/create-dlp-policy.ps1), so it's repeatable:

| Setting | Value |
|---|---|
| Exchange | `All`, limited to senders who are members of **PV-Label-Pilot** (Daniel) |
| SharePoint | **HR Team** site only |
| OneDrive | `All`, limited to content shared by members of **PV-Label-Pilot** |
| Mode | **`TestWithNotifications`**: simulation, with policy tips shown to users |
| Priority | 4 (after the four default policies) |

### 3. Rule: `Cards shared outside the organization`

| Setting | Value |
|---|---|
| Condition | **Credit Card Number**, 1 or more, **High** confidence |
| Condition | Shared with people **outside the organization** (`AccessScope NotInOrganization`) |
| Action | **Block access** for people outside the organization (`BlockAccessScope PerUser`) |
| User override | **Allowed with a business justification** |
| Notify | Owner, last modifier, site admin, with a custom policy tip |
| Incident report | To the site admin, all content |
| Alert | To the lab admin, severity **Medium** (used in Topic 7) |

The Topic 2 test showed `Fake-Payment-Cards` matches Credit Card Number at High (5 matches), so it should trigger this rule. The order-number file doesn't match at all.

![DLP policy list: lab policy in Test with notifications](screenshots/05-dlp-policy-list-simulation.jpg)

### 4. Test data
- **Email:** the fake card numbers from [`sample-data/`](sample-data/) pasted into the **message body** (not an attachment), sent by Daniel to an external personal mailbox. The address is kept out of this repo.
- **OneDrive:** the Topic 2 sample files had never reached Daniel's OneDrive (see [Topic 2](02-data-classification.md)), so I created `Fake-Payment-Cards.txt` in his OneDrive by typing in the same made-up card list, then shared it with the same external address.

### 5. Simulation test (`TestWithNotifications`)
All times UTC (local time was UTC−5).

| Time | Action | Result |
|---|---|---|
| 17:55 | Daniel emailed the card list to the external address (`DLP test 1 - simulation`) | Not blocked. Daniel got **two** notification emails, one from my policy and one from the **Default Office 365 DLP policy**. Both listed "sent to people outside your organization" and "Credit Card Number" |
| 17:57 | Daniel shared `Fake-Payment-Cards.txt` with the external address (edit link) | Share allowed, as expected in simulation |
| 17:58 | OneDrive notification | Office365 notification to Daniel: "shared with people outside your organization", "Credit Card Number" |
| ~17:59 | Policy page → Simulation overview | **0 matches found**, all three locations "Real-time". See troubleshooting |

![Simulation: notification email from the lab policy](screenshots/05-sim-email-notification-lab-policy.jpg)
![Simulation: notification email from the default Office 365 policy](screenshots/05-sim-email-notification-default-policy.jpg)
![Simulation: external share of the file was allowed](screenshots/05-sim-onedrive-share-allowed.jpg)
![Simulation: OneDrive notification from the lab policy](screenshots/05-sim-onedrive-notification-lab-policy.jpg)
![Policy details](screenshots/05-dlp-policy-details.jpg)
![Simulation overview still at 0 matches](screenshots/05-dlp-simulation-dashboard.jpg)

### 6. Turned the policy on
The portal's **Turn the policy on** button did nothing when clicked, so I switched the mode with [`scripts/set-dlp-mode.ps1`](scripts/set-dlp-mode.ps1) (`Set-DlpCompliancePolicy -Mode Enable`, prints the mode before and after). Mode read back as **Enable** at **18:01:12 UTC**.

### 7. Enforcement test

| Time | Action | Result |
|---|---|---|
| 18:02 | Daniel sent the same content again (`DLP test 2 - enforced`) | **Blocked.** "Message Blocked… The message wasn't delivered to all recipients", listing external recipient, Credit Card Number and the sender. No override offered |
| ~18:03 | Opened the already-shared `Fake-Payment-Cards.txt` in OneDrive as Daniel | Red policy-tip icon on the file; Details pane: "This item contains sensitive information…" |
| ~18:03 | Opened the full policy tip | My custom tip text, **Report an issue** and **Override** |
| ~18:03 | Overrode with justification *"Lab test: fake card data shared with the payment processor contact for reconciliation (approved by finance)."* | "Policy overridden." |
| 18:04 | New draft to the external address with the card list (`DLP test 3 - override`) | **No policy tip** appeared in Outlook on the web, so there was nothing to override. Draft discarded |

![Enforced: email blocked](screenshots/05-enforced-email-blocked.jpg)
![Enforced: policy tip on the file in OneDrive](screenshots/05-enforced-onedrive-policy-tip.jpg)
![Enforced: policy tip with Override](screenshots/05-enforced-policy-tip-override.jpg)
![Enforced: override with business justification submitted](screenshots/05-enforced-override-submitted.jpg)

## Verification

| Check | Result |
|---|---|
| Policy and rule exist with the right settings | ✅ `Get-DlpCompliancePolicy` / `Get-DlpComplianceRule` read back at 17:03 UTC: mode TestWithNotifications, AccessScope NotInOrganization, BlockAccess True (PerUser), override WithJustification, severity Medium |
| Simulation notifies but doesn't block | ✅ Email and external share both went through; notifications arrived for both (17:55, 17:58) |
| Simulation dashboard counts the matches | ❌ 0 matches at ~17:59 UTC; not rechecked before enforcing |
| Policy turned on | ✅ Mode `Enable` at 18:01:12 UTC (PowerShell) |
| Email with card numbers to an external recipient is blocked | ✅ Blocked at 18:02 UTC |
| OneDrive file shared externally shows a policy tip | ✅ |
| User can override with a business justification (OneDrive) | ✅ "Policy overridden" |
| User can override with a business justification (email) | ❌ Not verified: no policy tip in Outlook on the web by 18:04 UTC |
| External recipient actually loses access to the file, and regains it after the override | ⏳ Not tested from the external side |
| What arrived in the external mailbox | ⏳ Not checked |
| DLP alert and incident report | ⏳ Checked in Topic 7. Alerts depend on the unified audit log, which was off (Topic 1) |

## Troubleshooting

| Problem | Cause | Fix |
|---|---|---|
| `New-DlpCompliancePolicy` failed: *"Only 'All' can be provided for ExchangeLocation parameter"* | **Confirmed:** a DLP policy's Exchange location can't name a group | Use `-ExchangeLocation All -ExchangeSenderMemberOf <group>` |
| `New-DlpComplianceRule` failed: *"The value 'SiteAdmin' specified for NotifyUser parameter should be vaild SMTP address"* (Microsoft's spelling) | **Confirmed:** `-GenerateAlert` needs an email address. `SiteAdmin` is accepted for the incident report but not for the alert | Pass the admin's address. The script reads it from the signed-in session, so it isn't stored in the script |
| Policy details panel in the portal stuck on "Loading…" | Not investigated. It loaded later | Read the policy and rules in PowerShell instead |
| **Turn the policy on** did nothing | Not investigated | `Set-DlpCompliancePolicy -Mode Enable` via `set-dlp-mode.ps1` |
| Two notification emails for one message | **Confirmed:** both my policy and Microsoft's Default Office 365 DLP policy matched (card numbers sent externally) | Expected. When several policies match, the most restrictive action applies, so my block wins |
| Simulation overview showed 0 matches although notifications had already been sent | Unknown. Possibly a reporting delay, or tied to the audit log being off; neither confirmed | Rely on the notifications and the enforcement test; recheck the dashboard later |
| No policy tip in Outlook on the web, so no email override | Unknown. Policy tips in Outlook can take time after a policy changes; not confirmed here | Not fixed. Exchange still blocked the message on the server. Retest later |
| Sample files weren't in OneDrive | They were never uploaded in Topic 2 | Created the test file directly in OneDrive |

## Takeaways
- Inventory the existing DLP policies before adding one. Microsoft's defaults were already watching card numbers here.
- Exchange can't be scoped by naming a group as the location. Use `All` plus a sender-group condition.
- Simulation with notifications is a safe way to see what users will see before anything is blocked.
- The server-side block in Exchange works even when the client never shows a policy tip, but then the user gets no chance to override. Test both the client experience and the block.
- Don't rely on the simulation dashboard alone. Here the notifications proved the rule matched while the dashboard still said 0.
