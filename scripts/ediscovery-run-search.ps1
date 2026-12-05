# Topic 11: starts the case search and reads back the results and the hold's status.
# Since 2025, Start-ComplianceSearch needs a search-only session: Connect-IPPSSession -EnableSearchOnlySession
# (ExchangeOnlineManagement 3.9.0+). Without it the search fails with "AADSTS500011 ... cpfdwebservicecloudapp.net".
# Run from macOS with: pwsh ./scripts/ediscovery-run-search.ps1   (one sign-in: Security & Compliance)
# Changes nothing except running the search. Full output goes to private/ediscovery-search.txt.
Import-Module ExchangeOnlineManagement
$out = Join-Path $PSScriptRoot '..' 'private' 'ediscovery-search.txt'
$log = [System.Collections.Generic.List[string]]::new()
function Note($text) { $text; $log.Add([string]$text) }

$caseName   = 'Lab - Topic 11 card data investigation'
$holdName   = 'Lab - Topic 11 hold (Daniel)'
$searchName = 'Lab - Topic 11 search (card data)'

Connect-IPPSSession -EnableSearchOnlySession -ShowBanner:$false
try {
    Note "Started (UTC): $((Get-Date).ToUniversalTime().ToString('u'))"
    $me = (Get-ConnectionInformation | Select-Object -First 1).UserPrincipalName
    $tenantPrefix = ($me -split '@')[1] -replace '\.onmicrosoft\.com$', ''
    function Clean($s) { ($s -replace [regex]::Escape($tenantPrefix), '<tenant>') -replace '[\w.-]+@[\w.-]*onmicrosoft\.com', '<admin UPN>' }

    Start-ComplianceSearch -Identity $searchName -ErrorAction Stop
    $t0 = Get-Date
    do { Start-Sleep -Seconds 10; $s = Get-ComplianceSearch -Identity $searchName } while ($s.Status -notin 'Completed', 'Failed' -and ((Get-Date) - $t0).TotalMinutes -lt 10)
    Note "Search: $($s.Status) | query: $($s.ContentMatchQuery)"
    Note "  items: $($s.Items) | size: $($s.Size) bytes | unindexed: $($s.UnindexedItems) | errors: $(Clean $s.Errors)"
    foreach ($line in ($s.SuccessResults -split "`n")) { if ($line.Trim()) { Note ("  " + (Clean $line)) } }

    $h = Get-CaseHoldPolicy -Identity $holdName -Case $caseName -DistributionDetail -ErrorAction SilentlyContinue
    if ($h) {
        Note "Hold: Enabled $($h.Enabled) | DistributionStatus $($h.DistributionStatus)"
        foreach ($d in $h.DistributionResults) { Note "  hold result: $(Clean $d)" }
        $r = Get-CaseHoldRule -Policy $holdName
        Note "Hold rule: $($r.Name) | query: '$($r.ContentMatchQuery)' (empty = hold everything)"
    }
    $c = Get-ComplianceCase -Identity $caseName
    Note "Case: $($c.Name) | Status $($c.Status) | CaseType $($c.CaseType)"
    Note "Finished (UTC): $((Get-Date).ToUniversalTime().ToString('u'))"
}
catch { Note "FAILED: $(Clean $_.Exception.Message)" }
finally {
    Disconnect-ExchangeOnline -Confirm:$false
    $log | Set-Content $out
}
