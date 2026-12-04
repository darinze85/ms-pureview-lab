# 03 – Sensitivity labels

**Status:** ✅ Done in Word on the web (one open item: the downgrade justification prompt didn't appear; desktop app not tested)
**Date:** 2026-12-04

## Concepts

### What a sensitivity label does
A sensitivity label is a tag that stays with a file or email (it's stored in the file's metadata), plus optional **protection** that's enforced wherever the item goes:
- **Content marking:** a header, footer or watermark added to the document or email.
- **Encryption (access control):** only the people you list can open the item, with the rights you choose (view, edit, print, forward…). It's enforced even after the file leaves the tenant.
- **Container settings** (Teams, groups, sites) are a separate scope, covered in Topic 4.

### Labels vs label policies
| | Label | Label policy |
|---|---|---|
| What it is | The tag and its protection settings | Who gets which labels in their apps, plus behaviour settings |
| Where | Information Protection → Sensitivity labels | Information Protection → Policies → Label publishing |
| Settings | Name, scope, encryption, marking, auto-labeling in apps | Labels to publish, users/groups, default label, mandatory labeling, justification to downgrade |

A label does nothing until a policy publishes it. A user who is in several policies gets the labels from all of them, and the settings from the highest-priority policy.

### Priority
Every label has a priority number: higher means more sensitive. Priority drives:
- **Downgrade justification:** going from a higher to a lower label counts as "lowering" the classification.
- Which label wins when several could apply (auto-labeling, email inheriting labels from attachments).

### Modern label scheme: label groups
This tenant uses Microsoft's **modern label scheme**. Parent labels are now **label groups**: folders that hold labels but can't be applied themselves and have no protection settings. In the older scheme, these were "parent labels with sublabels".

## Starting point: Microsoft's default labels
The trial tenant already had Microsoft's default labels, created automatically on 2026-11-14: **Personal, Public, General, Confidential, Highly Confidential**, with groups for the last three. A **Global sensitivity label policy** publishes them to all accounts. That policy:
- sets **General/All Employees (unrestricted)** as the default label for documents, emails and meetings, and
- requires a justification to remove a label or lower its classification.

![Default labels](screenshots/03-default-labels.jpg)
![Default label policy](screenshots/03-default-label-policy.jpg)

I left these alone. The lab labels sit alongside them, with a `Lab` prefix so they're easy to tell apart and to remove later.

## Configuration

### 1. Taxonomy

| Priority | Label | Type | Protection |
|---|---|---|---|
| 12 | **Lab Internal** | Label | Footer: `INTERNAL - Lab Internal label - do not share outside the company` (10 pt, black) |
| 13 | **Lab Confidential** | Label group | none (groups can't hold settings) |
| 14 | Lab Confidential → **Standard** | Label | Header: `CONFIDENTIAL - Standard` (12 pt) |
| 15 | Lab Confidential → **Guests Blocked** | Label | Header: `CONFIDENTIAL - Guests Blocked - encrypted, company users only` (12 pt, red) **plus encryption** |

All three labels are scoped to **Files & other data assets** and **Emails**. I unticked Meetings to keep the test simple. **Groups & sites** was greyed out, because container labels aren't turned on yet (that's Topic 4).

![Lab taxonomy](screenshots/03-lab-taxonomy.jpg)

I didn't create a separate "Lab Public", because Microsoft's default **Public** label already covers it and is published to everyone.

### 2. Lab Internal: footer only
**Sensitivity labels → Create → Label**: name and description → scope Files + Emails → **Apply content marking** → footer.

![Footer settings](screenshots/03-internal-footer.jpg)
![Lab Internal review](screenshots/03-internal-review.jpg)

### 3. Lab Confidential: label group with two labels
- **Create → Label group** `Lab Confidential`.
- From the group's **⋮ → Create label in group**: `Standard` (header only), and `Guests Blocked`.

**Guests Blocked encryption settings:**
- **Control access → Assign permissions now**
- User access expires: **Never**. Offline access: **Always**.
- **Assign permissions → Add all users and groups in your organization**, permission **Co-Author** (view, edit, save, print, copy, reply, forward; not change permissions).
- The "all users in your organization" entry is stored as the tenant's built-in Microsoft domain, and it covers every account in the tenant. Guests and outside recipients aren't included, so they can't open the item. That's what makes it "Guests Blocked".

![Encryption settings (tenant domain redacted)](screenshots/03-guests-blocked-encryption.jpg)
![Guests Blocked review](screenshots/03-guests-blocked-review.jpg)

### 4. Pilot group
I created a Microsoft 365 group, **PV-Label-Pilot**, in Entra with **daniel@blanny.us** as its only member. Label policies need a group with an email address: a Microsoft 365 group, distribution group or mail-enabled security group. A plain security group can't be used.

### 5. Publishing policy
**Policies → Label publishing → Publish label**:

| Setting | Value |
|---|---|
| Labels | Lab Internal, Lab Confidential/Standard, Lab Confidential/Guests Blocked (the group gets published automatically) |
| Admin units | Full directory |
| Users and groups | **Include only specific → PV-Label-Pilot** |
| Justification to remove or lower a label | ✅ On |
| Mandatory labeling | Off (so it doesn't get in the way of testing) |
| Default label (documents, email, meetings, Fabric) | None |
| Name | `Lab Label Policy - Pilot` |

![Labels in policy](screenshots/03-policy-labels.jpg)
![Policy scope](screenshots/03-policy-scope-pilot-group.jpg)
![Policy review](screenshots/03-policy-review.jpg)

The scope dialog makes an important point: publishing controls who can **apply** the labels. It doesn't control who can **open** encrypted content. That's decided only by the label's encryption permissions.

The policy was created at **14:05 UTC**. Microsoft says publishing can take **up to 24 hours** to reach users' apps.

### 6. Fixed the order inside the label group
New labels are added at the **top** of their group by default. So `Standard` (created second) ended up **above** `Guests Blocked`, which made the encrypted label the *less* sensitive one. I used **Guests Blocked → ⋮ → Move down** so that Standard is 14 and Guests Blocked is 15 (see Troubleshooting).

## Verification

Checked from the Mac with [`scripts/check-labels.ps1`](scripts/check-labels.ps1) (read-only, Security & Compliance PowerShell):

| Check | Result |
|---|---|
| Labels exist with the intended scope | ✅ `Get-Label`: Lab Internal (12), Lab Confidential (13, label group), Standard (14), Guests Blocked (15). All three labels show `File, Email` |
| Policy targets the pilot group only | ✅ `Get-LabelPolicy`: `ModernGroupLocation = PV-Label-Pilot`, no Exchange-wide location |
| Policy publishes the right labels | ✅ Labels: Lab Internal, Lab Confidential, Lab Confidential - Guests Blocked, Lab Confidential - Standard |
| Downgrade justification is on | ✅ Policy settings include `requiredowngradejustification = true`, `mandatory = false` |
| Policy priority | `1` (above the Global policy at 0) |
| Distribution | `DistributionStatus : Pending` at 14:05 UTC, but the labels were already showing in Daniel's Word on the web by **14:14 UTC** (under 10 minutes; Microsoft allows up to 24 h) |
| Daniel sees the Lab labels in Word on the web | ✅ The Sensitivity menu shows Lab Internal and **Lab Confidential → Guests Blocked / Standard** next to Microsoft's defaults. The Guests Blocked tooltip shows the user description, and its icon has a lock (encryption) |
| Guests Blocked adds the header and encrypts | ✅ Red header `CONFIDENTIAL - Guests Blocked - encrypted, company users only`. The label icon next to the file name changed to the locked version |
| Standard adds its header | ✅ Header `CONFIDENTIAL - Standard`, replacing the red one |
| Changing Guests Blocked → Standard asks for a justification | ❌ **No prompt appeared** (see Troubleshooting) |
| Default label for Daniel | ⚠️ A new blank document opened as **General** (Microsoft's default label from the Global policy), so this pilot policy's "no default" didn't override it. Cause not confirmed |
| Lab Internal adds the footer | ⏳ Not tested |
| Labels in a desktop Office app (on LAB-19995) | ⏭️ Skipped to save time |

![Daniel's label menu in Word on the web](screenshots/03-daniel-word-label-menu.png)
![Guests Blocked applied](screenshots/03-daniel-guests-blocked-header.png)
![Downgraded to Standard](screenshots/03-daniel-standard-header.png)

## Troubleshooting

| Problem | Cause | Fix |
|---|---|---|
| `Standard` ended up **above** `Guests Blocked` (14 vs 15 reversed) | **Confirmed:** a new label is added at the highest priority *within its group* ("Highest in label group" on the details page), so the label created last ends up on top | **Guests Blocked → ⋮ → Move down** (in this list, down means a higher number). Then rechecked the numbers |
| Every label or policy save took about 30–60 seconds ("Submitting…") | **Not investigated.** The browser's network log showed the request still pending, then succeeding | Wait. Check the network tab before assuming a failure |
| Guests Blocked → Standard didn't ask for a justification, although the policy has `requiredowngradejustification = true` | **Unresolved.** Possible explanations, none confirmed: both labels are in the same label group (Microsoft's docs describe the prompt when moving to a *lower-priority* label, and may treat sublabels of one group differently); Word on the web may behave differently from the desktop apps; or the policy setting hadn't fully reached the client (status was still Pending) | Retest after the policy shows `Success`, and try going from Guests Blocked to Lab Internal (a different group) and in desktop Word |
| New documents opened as **General** for Daniel even though the pilot policy sets no default label | **Unresolved.** Microsoft documents that the highest-priority policy's settings win, which would mean no default. But "none" may not count as a setting that overrides another policy's default. Not confirmed | If the pilot shouldn't get General, set an explicit default in the pilot policy |
| `Groups & sites` scope greyed out | Container labels haven't been turned on for the tenant yet | Topic 4 |
| My first label-check script showed empty Encrypted/Header columns | **Confirmed:** the property names I guessed (e.g. `EncryptionEnabled`) came back empty from `Get-Label`. Microsoft's docs say protection settings are returned in `LabelActions` (JSON) | Changed the script to read the action types from `LabelActions`. **Not rerun yet** |

## Takeaways
- Check what's already there. Microsoft's default labels and an all-users policy were already in place, with a default label, so a new pilot policy has to be designed around them.
- Use a mail-enabled group for pilots. Label policies can't target a plain security group.
- Publishing scope ≠ access. Who can open encrypted content is set only by the encryption permissions.
- Check the priority numbers after creating labels. New labels go to the top of their group, which can quietly make a less protective label outrank a more protective one.
- Labels aren't instant. Allow up to 24 hours, and check `DistributionStatus` before you start debugging the client.
