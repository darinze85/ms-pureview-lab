# Follow-up to finish-topics-1-2-4.ps1.
#   1. Execute-AzureAdLabelSync again (the site label was created after the first sync), then retry
#      applying 'Lab Site - Internal Only' to the HR Team group.
#   2. Auto-labeling rules: switch to ConfidenceLevel High (min/maxconfidence are deprecated), then
#      restart the simulation (PowerShell warns that changes need StartSimulation).
#   3. Retry the Topic 1 audit search with a short time range.
# Run from macOS with: pwsh ./scripts/finish-topic4-retry.ps1   (two sign-ins: Exchange Online, then Security & Compliance)
# Full output goes to private/finish-topic4-retry.txt only.
Import-Module ExchangeOnlineManagement
$out = Join-Path $PSScriptRoot '..' 'private' 'finish-topic4-retry.txt'
$log = [System.Collections.Generic.List[string]]::new()
function Note($text) { $text; $log.Add([string]$text) }
Note "Started (UTC): $((Get-Date).ToUniversalTime().ToString('u'))"

Connect-ExchangeOnline -ShowBanner:$false
Connect-IPPSSession -ShowBanner:$false
try {
    # 1. Label sync, then retry the HR Team label
    try { Execute-AzureAdLabelSync -ErrorAction Stop; Note "Execute-AzureAdLabelSync: ran OK" }
    catch { Note "Execute-AzureAdLabelSync said: $($_.Exception.Message)" }

    $siteLabel = Get-Label -Identity 'Lab Site - Internal Only'
    $hr = Get-UnifiedGroup -Identity 'HR Team'
    $tries = 0; $done = $false
    while (-not $done -and $tries -lt 6) {
        $tries++
        try {
            Set-UnifiedGroup -Identity $hr.ExternalDirectoryObjectId -SensitivityLabelId $siteLabel.ImmutableId -ErrorAction Stop
            Note "Try $tries at $((Get-Date).ToUniversalTime().ToString('HH:mm')) UTC: Set-UnifiedGroup OK"; $done = $true
        } catch {
            Note "Try $tries at $((Get-Date).ToUniversalTime().ToString('HH:mm')) UTC: Set-UnifiedGroup failed: $(($_.Exception.Message) -replace '[0-9a-f]{8}-[0-9a-f-]{27}', '<label id>')"
            if ($tries -lt 6) { Start-Sleep -Seconds 120 }
        }
    }
    Start-Sleep -Seconds 20
    $hr2 = Get-UnifiedGroup -Identity $hr.ExternalDirectoryObjectId
    Note "HR Team now: has site label = $($hr2.SensitivityLabel -eq $siteLabel.ImmutableId), AllowAddGuests $($hr2.AllowAddGuests), AccessType $($hr2.AccessType)"

    # 2. Rules to ConfidenceLevel High, then restart simulation
    $pol = 'Lab Auto-label - Employee ID'
    $sit = @(@{ Name = 'Lab - Employee ID'; minCount = '1'; confidencelevel = 'High' })
    foreach ($r in Get-AutoSensitivityLabelRule -Policy $pol) {
        try { Set-AutoSensitivityLabelRule -Identity $r.Identity -ContentContainsSensitiveInformation $sit -ErrorAction Stop; Note "Rule updated to ConfidenceLevel High: $($r.Name)" }
        catch { Note "Set-AutoSensitivityLabelRule failed ($($r.Name)): $($_.Exception.Message)" }
    }
    try { Set-AutoSensitivityLabelPolicy -Identity $pol -StartSimulation $true -ErrorAction Stop; Note "StartSimulation: OK" }
    catch { Note "StartSimulation failed: $($_.Exception.Message)" }
    $p = Get-AutoSensitivityLabelPolicy -Identity $pol
    Note "Auto-label policy: Mode $($p.Mode), DistributionStatus $($p.DistributionStatus)"
    $log.Add(($p | Format-List | Out-String -Width 300))
    $log.Add((Get-AutoSensitivityLabelRule -Policy $pol | Format-List Name, Workload, ContentContainsSensitiveInformation | Out-String -Width 300))

    # 3. Audit search retry, last 3 hours
    $end = (Get-Date).ToUniversalTime(); $start = $end.AddHours(-3)
    try {
        $recs = Search-UnifiedAuditLog -StartDate $start -EndDate $end -ResultSize 100 -ErrorAction Stop
        Note "Audit search (last 3 h): $(@($recs).Count) records"
        $recs | Group-Object RecordType | Sort-Object Count -Descending | Select-Object -First 8 |
            ForEach-Object { Note ("  {0,-30} {1}" -f $_.Name, $_.Count) }
    } catch { Note "Audit search failed: $($_.Exception.Message)" }
    $a = Get-AdminAuditLogConfig
    Note "UnifiedAuditLogIngestionEnabled: $($a.UnifiedAuditLogIngestionEnabled)"
}
finally {
    Disconnect-ExchangeOnline -Confirm:$false
    Note "Finished (UTC): $((Get-Date).ToUniversalTime().ToString('u'))"
    $log | Set-Content $out
}
