# Topic 11: eDiscovery case with a hold and a search, for the custodian daniel@blanny.us.
#   Scenario: "Did Daniel send payment card data outside the company?" (the Topic 5/7 DLP test emails and files).
#   1. Checks the signed-in admin is in the eDiscovery Manager role group; adds it if not (needed to create cases).
#   2. Creates case 'Lab - Topic 11 card data investigation'.
#   3. Hold policy on Daniel's mailbox and OneDrive (whole locations, no query).
#   4. Search in the case on the same locations with a KQL query, started and read back.
# Run from macOS with: pwsh ./scripts/ediscovery-setup.ps1   (one sign-in: Security & Compliance)
# Skips anything that already exists. Full output goes to private/ediscovery-setup.txt.
# The OneDrive URL is built at run time from the signed-in tenant, so no tenant name is stored here.
# Undo (holds FIRST): Remove-CaseHoldPolicy -Identity 'Lab - Topic 11 hold (Daniel)' -Confirm:$false
#                     then Remove-ComplianceSearch, then Remove-ComplianceCase (case must be closed first).
Import-Module ExchangeOnlineManagement
$out = Join-Path $PSScriptRoot '..' 'private' 'ediscovery-setup.txt'
$log = [System.Collections.Generic.List[string]]::new()
function Note($text) { $text; $log.Add([string]$text) }

$caseName   = 'Lab - Topic 11 card data investigation'
$holdName   = 'Lab - Topic 11 hold (Daniel)'
$searchName = 'Lab - Topic 11 search (card data)'
$custodian  = 'daniel@blanny.us'
$query      = '"DLP test" OR "Fake-Payment-Cards" OR "QA-Test-Cards" OR "Credit Card Number"'

Connect-IPPSSession -ShowBanner:$false
try {
    Note "Started (UTC): $((Get-Date).ToUniversalTime().ToString('u'))"
    $me = (Get-ConnectionInformation | Select-Object -First 1).UserPrincipalName
    $tenantPrefix = ($me -split '@')[1] -replace '\.onmicrosoft\.com$', ''
    $oneDrive = "https://$tenantPrefix-my.sharepoint.com/personal/$($custodian -replace '[@.]', '_')"

    # 1. Role
    # Get-RoleGroupMember didn't return a matchable UPN in this tenant, so just try to add and treat
    # "already a member" as success.
    try {
        Add-RoleGroupMember -Identity 'eDiscoveryManager' -Member $me -Confirm:$false -ErrorAction Stop
        Note "Added the admin to eDiscovery Manager. If the next steps fail with an access error, wait for the role to apply and rerun."
    } catch {
        if ($_.Exception.Message -match 'already a member') { Note "Admin already in eDiscovery Manager" } else { throw }
    }

    # 2. Case
    if (-not (Get-ComplianceCase -Identity $caseName -ErrorAction SilentlyContinue)) {
        New-ComplianceCase -Name $caseName -Description 'Purview lab Topic 11: did the test user send payment card data outside the company? Dummy data only.' -ErrorAction Stop | Out-Null
        Note "Created case '$caseName'"
    } else { Note "Case exists" }

    # 3. Hold
    # The first run failed with "Policy ... failed to be deployed. ... retry the policy operation after some time",
    # which can leave the policy without its rule. So: create what's missing, then retry distribution if it errored.
    try {
        $hp = Get-CaseHoldPolicy -Identity $holdName -Case $caseName -ErrorAction SilentlyContinue
        if (-not $hp) {
            New-CaseHoldPolicy -Name $holdName -Case $caseName -ExchangeLocation $custodian -SharePointLocation $oneDrive -Enabled $true -ErrorAction Stop | Out-Null
            Note "Created hold policy '$holdName' (mailbox + OneDrive)"
        } else { Note "Hold policy exists: DistributionStatus $($hp.DistributionStatus)" }
        if (-not (Get-CaseHoldRule -Policy $holdName -ErrorAction SilentlyContinue)) {
            New-CaseHoldRule -Name "$holdName rule" -Policy $holdName -ErrorAction Stop | Out-Null
            Note "Created hold rule (no query: everything in the locations is held)"
        } else { Note "Hold rule exists" }
        $hp = Get-CaseHoldPolicy -Identity $holdName -Case $caseName
        if ($hp.DistributionStatus -notin 'Success', 'Pending') {
            Set-CaseHoldPolicy -Identity $holdName -RetryDistribution -ErrorAction Stop
            Note "Retried hold distribution (status was $($hp.DistributionStatus))"
        }
    } catch { Note "Hold step failed: $($_.Exception.Message)" }

    # 4. Search
    if (-not (Get-ComplianceSearch -Identity $searchName -Case $caseName -ErrorAction SilentlyContinue)) {
        New-ComplianceSearch -Name $searchName -Case $caseName -ExchangeLocation $custodian -SharePointLocation $oneDrive -ContentMatchQuery $query -ErrorAction Stop | Out-Null
        Note "Created search '$searchName' with query: $query"
    }
    Start-ComplianceSearch -Identity $searchName -ErrorAction Stop
    $t0 = Get-Date
    do { Start-Sleep -Seconds 10; $s = Get-ComplianceSearch -Identity $searchName } while ($s.Status -notin 'Completed', 'Failed' -and ((Get-Date) - $t0).TotalMinutes -lt 10)
    Note "Search status: $($s.Status) | items: $($s.Items) | size: $($s.Size) bytes | unindexed: $($s.UnindexedItems) | errors: $($s.Errors)"
    foreach ($line in ($s.SuccessResults -split "`n")) { if ($line.Trim()) { Note ("  " + ($line -replace [regex]::Escape($tenantPrefix), '<tenant>')) } }

    $h = Get-CaseHoldPolicy -Identity $holdName -Case $caseName -DistributionDetail -ErrorAction SilentlyContinue
    if ($h) {
        Note "Hold: Enabled $($h.Enabled) | DistributionStatus $($h.DistributionStatus)"
        foreach ($d in $h.DistributionResults) { Note "  hold result: $($d -replace [regex]::Escape($tenantPrefix), '<tenant>')" }
    } else { Note "Hold: not found" }
    Note "Finished (UTC): $((Get-Date).ToUniversalTime().ToString('u'))"
}
catch { Note "FAILED: $($_.Exception.Message)" }
finally {
    Disconnect-ExchangeOnline -Confirm:$false
    $log | Set-Content $out
}
