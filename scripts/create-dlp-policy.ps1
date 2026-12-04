# Topic 5: creates the DLP policy 'Lab DLP - Payment cards' in SIMULATION mode (policy tips shown, nothing blocked).
#   Locations: email sent by members of PV-Label-Pilot (ExchangeLocation must be All, so it is scoped with ExchangeSenderMemberOf), the HR Team site, OneDrive files shared by PV-Label-Pilot members
#   Rule: Credit Card Number (High confidence, 1+) shared with people outside the organization
#         -> block external access, allow override with business justification, policy tip, incident report + alert
# Run from macOS with: pwsh ./scripts/create-dlp-policy.ps1   (two sign-ins: Exchange Online, then Security & Compliance)
# Skips anything that already exists. To turn it on later:
#   Set-DlpCompliancePolicy -Identity 'Lab DLP - Payment cards' -Mode Enable
# Full output goes to private/dlp-create.txt only.
Import-Module ExchangeOnlineManagement
$out = Join-Path $PSScriptRoot '..' 'private' 'dlp-create.txt'
$log = [System.Collections.Generic.List[string]]::new()
function Note($text) { $text; $log.Add([string]$text) }
Note "Started (UTC): $((Get-Date).ToUniversalTime().ToString('u'))"

$policyName = 'Lab DLP - Payment cards'
$ruleName   = 'Cards shared outside the organization'
$tip = 'This item contains payment card numbers. Sharing it outside the organization is blocked. If you have a business reason, you can override and give a justification.'

Connect-ExchangeOnline -ShowBanner:$false
Connect-IPPSSession -ShowBanner:$false
try {
    $pilot = Get-UnifiedGroup -Identity 'PV-Label-Pilot'
    $hr    = Get-UnifiedGroup -Identity 'HR Team'
    $me    = (Get-ConnectionInformation | Select-Object -First 1).UserPrincipalName   # alert recipient must be an SMTP address

    $pol = Get-DlpCompliancePolicy -Identity $policyName -ErrorAction SilentlyContinue
    if (-not $pol) {
        try {
            $pol = New-DlpCompliancePolicy -Name $policyName `
                -Comment 'Purview lab Topic 5: fake card numbers, scoped to the pilot group and HR Team' `
                -ExchangeLocation All -ExchangeSenderMemberOf $pilot.PrimarySmtpAddress `
                -SharePointLocation $hr.SharePointSiteUrl `
                -OneDriveLocation All -OneDriveSharedByMemberOf $pilot.PrimarySmtpAddress `
                -Mode TestWithNotifications -ErrorAction Stop
            Note "Created policy (TestWithNotifications = simulation with policy tips)."
        } catch { Note "New-DlpCompliancePolicy failed: $($_.Exception.Message)" }
    } else { Note "Policy already exists; not recreated." }

    if ($pol -and -not (Get-DlpComplianceRule -Policy $policyName -ErrorAction SilentlyContinue | Where-Object Name -eq $ruleName)) {
        try {
            New-DlpComplianceRule -Name $ruleName -Policy $policyName `
                -ContentContainsSensitiveInformation @{ Name = 'Credit Card Number'; minCount = '1'; confidencelevel = 'High' } `
                -AccessScope NotInOrganization `
                -BlockAccess $true -BlockAccessScope PerUser `
                -NotifyUser Owner, LastModifier, SiteAdmin `
                -NotifyAllowOverride WithJustification `
                -NotifyPolicyTipCustomText $tip `
                -GenerateIncidentReport SiteAdmin -IncidentReportContent All `
                -GenerateAlert $me -ReportSeverityLevel Medium `
                -ErrorAction Stop | Out-Null
            Note "Created rule: $ruleName"
        } catch { Note "New-DlpComplianceRule failed: $($_.Exception.Message)" }
    }

    $pol = Get-DlpCompliancePolicy -Identity $policyName -ErrorAction SilentlyContinue
    if (-not $pol) { Note "Policy not found after create; stopping."; return }
    Note "Policy: Mode $($pol.Mode), Priority $($pol.Priority), DistributionStatus $($pol.DistributionStatus), Workload $($pol.Workload)"
    Note "  Exchange locations $(@($pol.ExchangeLocation).Count), ExchangeSenderMemberOf $(@($pol.ExchangeSenderMemberOf).Count), SharePoint $(@($pol.SharePointLocation).Count), OneDrive $(@($pol.OneDriveLocation).Count), OneDriveSharedByMemberOf $(@($pol.OneDriveSharedByMemberOf).Count)"
    $log.Add(($pol | Format-List | Out-String -Width 300))
    $r = Get-DlpComplianceRule -Policy $policyName
    Note "Rule: $($r.Name) | AccessScope $($r.AccessScope) | BlockAccess $($r.BlockAccess) ($($r.BlockAccessScope)) | Override $(@($r.NotifyAllowOverride) -join ',') | Severity $($r.ReportSeverityLevel)"
    $log.Add(($r | Format-List | Out-String -Width 300))
}
finally {
    Disconnect-ExchangeOnline -Confirm:$false
    Note "Finished (UTC): $((Get-Date).ToUniversalTime().ToString('u'))"
    $log | Set-Content $out
}
