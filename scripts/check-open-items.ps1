# Read-only: rechecks the items earlier topics left waiting, in one run.
#   Exchange Online:      audit ingestion setting, and whether ANY audit records exist for the last 24 hours (Topics 1, 7, 10, 12)
#   Security & Compliance: eDiscovery hold deployment (Topic 11), retention and record label policies (Topics 8, 9),
#                          site label policy and auto-labeling simulation (Topic 4), DLP policy mode (Topic 5)
# Run from macOS with: pwsh ./scripts/check-open-items.ps1   (two sign-ins: Exchange Online, then Security & Compliance)
# Changes nothing. Full output goes to private/open-items-check.txt.
Import-Module ExchangeOnlineManagement
$out = Join-Path $PSScriptRoot '..' 'private' 'open-items-check.txt'
$log = [System.Collections.Generic.List[string]]::new()
function Note($text) { $text; $log.Add([string]$text) }
function Mask([string]$s) {
    $s = $s -replace '[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.onmicrosoft\.com', '[lab admin]'
    $s = $s -replace 'https://[A-Za-z0-9-]+(-my)?\.sharepoint\.com', 'https://<tenant>.sharepoint.com'
    $s
}
Note "Checked (UTC): $((Get-Date).ToUniversalTime().ToString('u'))"

# --- Exchange Online: audit ---
Connect-ExchangeOnline -ShowBanner:$false
try {
    Note "== Audit (Topics 1, 7, 10, 12)"
    Note "UnifiedAuditLogIngestionEnabled: $((Get-AdminAuditLogConfig).UnifiedAuditLogIngestionEnabled)"
    try {
        $r = Search-UnifiedAuditLog -StartDate (Get-Date).AddHours(-24) -EndDate (Get-Date) -ResultSize 100 -ErrorAction Stop
        Note "Audit records in the last 24 hours (first page, max 100): $(@($r).Count)"
        if ($r) {
            $r | Group-Object RecordType | Sort-Object Count -Descending | Select-Object -First 8 | ForEach-Object { Note "  $($_.Name): $($_.Count)" }
            Note "  newest: $(($r | Sort-Object CreationDate -Descending | Select-Object -First 1).CreationDate.ToString('yyyy-MM-dd HH:mm:ss')) (already UTC)"
        }
    } catch { Note "Search-UnifiedAuditLog failed: $(Mask $_.Exception.Message)" }
}
catch { Note "Exchange part FAILED: $(Mask $_.Exception.Message)" }
finally { Disconnect-ExchangeOnline -Confirm:$false }

# --- Security & Compliance ---
Connect-IPPSSession -ShowBanner:$false
try {
    Note "== eDiscovery hold (Topic 11)"
    $h = Get-CaseHoldPolicy -Identity 'Lab - Topic 11 hold (Daniel)' -Case 'Lab - Topic 11 card data investigation' -DistributionDetail -ErrorAction SilentlyContinue
    if ($h) {
        Note "Enabled $($h.Enabled) | DistributionStatus $($h.DistributionStatus)"
        foreach ($d in $h.DistributionResults) { $j = "$d"; Note "  $(Mask ($j -replace '"ObjectId":"[^"]*",', ''))" }
    } else { Note "Hold not found" }

    Note "== Label and retention policies (Topics 3, 4, 8, 9)"
    foreach ($n in 'Lab Label Policy - Pilot', 'Lab Site Label Policy') {
        $p = Get-LabelPolicy -Identity $n -ErrorAction SilentlyContinue
        if ($p) { Note "$n | DistributionStatus $($p.DistributionStatus)" } else { Note "$n | not found" }
    }
    foreach ($n in 'Lab - Retention label policy (HR Team)', 'Lab - HR Team retain 1 year', 'Lab - Record label policy (HR Team)') {
        $p = Get-RetentionCompliancePolicy -Identity $n -DistributionDetail -ErrorAction SilentlyContinue
        if ($p) {
            Note "$n | Enabled $($p.Enabled) | DistributionStatus $($p.DistributionStatus)"
            foreach ($d in $p.DistributionResults) { Note "  $(Mask "$d")" }
        } else { Note "$n | not found" }
    }

    Note "== Auto-labeling simulation (Topic 4)"
    $a = Get-AutoSensitivityLabelPolicy -Identity 'Lab Auto-label - Employee ID' -ErrorAction SilentlyContinue
    if ($a) {
        Note "Mode $($a.Mode) | DistributionStatus $($a.DistributionStatus)"
        foreach ($prop in 'SimulationStatus', 'SimulationProgress', 'SimulationItemsCount', 'TotalItemsMatchedCount', 'LastSimulationCompletedTime') {
            if ($a.PSObject.Properties[$prop]) { Note "  ${prop}: $($a.$prop)" }
        }
    } else { Note "Auto-labeling policy not found" }

    Note "== DLP (Topic 5)"
    $d = Get-DlpCompliancePolicy -Identity 'Lab DLP - Payment cards' -ErrorAction SilentlyContinue
    if ($d) { Note "Lab DLP - Payment cards | Mode $($d.Mode) | DistributionStatus $($d.DistributionStatus)" }
}
catch { Note "Security & Compliance part FAILED: $(Mask $_.Exception.Message)" }
finally {
    Disconnect-ExchangeOnline -Confirm:$false
    Note "Finished (UTC): $((Get-Date).ToUniversalTime().ToString('u'))"
    $log | Set-Content $out
}
