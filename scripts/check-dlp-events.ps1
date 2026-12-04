# Read-only (Topic 7): are DLP rule matches reaching the audit log and Activity explorer?
#   1. Audit ingestion setting
#   2. Search-UnifiedAuditLog for DLP record types (Exchange, SharePoint/OneDrive) over the last 6 hours
#   3. Export-ActivityExplorerData filtered to DLP rule matches over the last 6 hours
#   4. The lab rule's alert settings
# Run from macOS with: pwsh ./scripts/check-dlp-events.ps1   (two sign-ins: Exchange Online, then Security & Compliance)
# Changes nothing. Console output shows counts and times only; full output goes to private/dlp-events.txt.
Import-Module ExchangeOnlineManagement
$out = Join-Path $PSScriptRoot '..' 'private' 'dlp-events.txt'
$log = [System.Collections.Generic.List[string]]::new()
function Note($text) { $text; $log.Add([string]$text) }
Note "Checked (UTC): $((Get-Date).ToUniversalTime().ToString('u'))"
$end = (Get-Date).ToUniversalTime(); $start = $end.AddHours(-6)

Connect-ExchangeOnline -ShowBanner:$false
Connect-IPPSSession -ShowBanner:$false
try {
    Note "UnifiedAuditLogIngestionEnabled: $((Get-AdminAuditLogConfig).UnifiedAuditLogIngestionEnabled)"

    foreach ($rt in 'ComplianceDLPExchange', 'ComplianceDLPSharePoint') {
        try {
            $recs = @(Search-UnifiedAuditLog -StartDate $start -EndDate $end -RecordType $rt -ResultSize 200 -ErrorAction Stop)
            Note "Audit $rt (last 6 h): $($recs.Count) records"
            foreach ($r in $recs | Sort-Object CreationDate) {
                $d = $r.AuditData | ConvertFrom-Json
                $rules = ($d.PolicyDetails | ForEach-Object { "$($_.PolicyName) / $(($_.Rules | ForEach-Object RuleName) -join ',')" }) -join '; '
                Note ("  {0:u}  {1,-22} {2}" -f $r.CreationDate.ToUniversalTime(), $r.Operations, $rules)
            }
            $log.Add(($recs | Select-Object -ExpandProperty AuditData | Out-String -Width 400))
        } catch { Note "Audit $rt failed: $($_.Exception.Message)" }
    }

    try {
        $a = Export-ActivityExplorerData -StartTime $start.ToString('MM/dd/yyyy HH:mm:ss') -EndTime $end.ToString('MM/dd/yyyy HH:mm:ss') `
            -Filter1 @('Activity', 'DLPRuleMatch') -OutputFormat Json -PageSize 100 -ErrorAction Stop
        Note "Activity explorer DLPRuleMatch (last 6 h): $($a.RecordCount)"
        if ($a.ResultData) {
            foreach ($row in ($a.ResultData | ConvertFrom-Json)) {
                Note ("  {0}  {1,-10} {2,-28} {3}" -f $row.Happened, $row.Workload, $row.FileName ?? $row.Subject, ($row.PolicyMatchInfo.RuleName ?? $row.RuleName))
            }
            $log.Add($a.ResultData)
        }
    } catch { Note "Activity explorer failed: $($_.Exception.Message)" }

    $r = Get-DlpComplianceRule -Identity 'Cards shared outside the organization'
    Note "Rule alert settings: GenerateAlert set = $(@($r.GenerateAlert).Count -gt 0), ReportSeverityLevel $($r.ReportSeverityLevel), AlertProperties $($r.AlertProperties | ConvertTo-Json -Compress)"
    $p = Get-DlpCompliancePolicy -Identity 'Lab DLP - Payment cards'
    Note "Policy: Mode $($p.Mode), DistributionStatus $($p.DistributionStatus)"
}
finally {
    Disconnect-ExchangeOnline -Confirm:$false
    $log | Set-Content $out
}
