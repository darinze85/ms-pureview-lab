# Read-only (Topic 8): have the retention label and policies been distributed yet?
#   1. Retention label 'Lab - Retain 1 year' (Get-ComplianceTag)
#   2. Label policy and retention policy, with distribution status and per-location detail (Get-RetentionCompliancePolicy -DistributionDetail)
#   3. Their rules (Get-RetentionComplianceRule): retention duration, what it counts from, end action
# Run from macOS with: pwsh ./scripts/check-retention.ps1   (one sign-in: Security & Compliance)
# Changes nothing. Full output goes to private/retention-check.txt.
Import-Module ExchangeOnlineManagement
$out = Join-Path $PSScriptRoot '..' 'private' 'retention-check.txt'
$log = [System.Collections.Generic.List[string]]::new()
function Note($text) { $text; $log.Add([string]$text) }
Note "Checked (UTC): $((Get-Date).ToUniversalTime().ToString('u'))"

Connect-IPPSSession -ShowBanner:$false
try {
    $t = Get-ComplianceTag -Identity 'Lab - Retain 1 year'
    Note "Label: $($t.Name) | RetentionAction $($t.RetentionAction) | Duration $($t.RetentionDuration) d | From $($t.RetentionType)"

    foreach ($name in 'Lab - Retention label policy (HR Team)', 'Lab - HR Team retain 1 year') {
        $p = Get-RetentionCompliancePolicy -Identity $name -DistributionDetail
        Note "Policy: $($p.Name) | Enabled $($p.Enabled) | DistributionStatus $($p.DistributionStatus) | Mode $($p.Mode)"
        foreach ($d in $p.DistributionResults) { Note "  result: $d" }
        foreach ($r in Get-RetentionComplianceRule -Policy $name) {
            Note "  rule: $($r.Name) | Duration $($r.RetentionDuration) | From $($r.RetentionDurationDisplayHint) $($r.ExpirationDateOption) | Action $($r.RetentionComplianceAction) | Labels $($r.PublishComplianceTag)"
        }
        $log.Add(($p | Format-List | Out-String -Width 300))
    }
}
finally {
    Disconnect-ExchangeOnline -Confirm:$false
    $log | Set-Content $out
}
