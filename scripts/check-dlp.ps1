# Read-only: lists every DLP policy and its rules (mode, locations, SITs, conditions, actions).
# Run from macOS with: pwsh ./scripts/check-dlp.ps1   (one sign-in: Security & Compliance PowerShell)
# Changes nothing. Full output goes to private/dlp-check.txt only.
Import-Module ExchangeOnlineManagement
$out = Join-Path $PSScriptRoot '..' 'private' 'dlp-check.txt'
$log = [System.Collections.Generic.List[string]]::new()
function Note($text) { $text; $log.Add([string]$text) }
Note "Checked (UTC): $((Get-Date).ToUniversalTime().ToString('u'))"

Connect-IPPSSession -ShowBanner:$false
try {
    foreach ($p in Get-DlpCompliancePolicy | Sort-Object Priority) {
        Note "`n== $($p.Name) =="
        Note "  Mode $($p.Mode) | Priority $($p.Priority) | Workload $($p.Workload) | DistributionStatus $($p.DistributionStatus)"
        Note "  Exchange: $(@($p.ExchangeLocation).Count) | SharePoint: $(@($p.SharePointLocation).Count) | OneDrive: $(@($p.OneDriveLocation).Count) | Endpoint: $(@($p.EndpointDlpLocation).Count)"
        $log.Add(($p | Format-List | Out-String -Width 300))
        foreach ($r in Get-DlpComplianceRule -Policy $p.Name) {
            $sits = foreach ($g in @($r.ContentContainsSensitiveInformation)) {
                foreach ($s in @($g)) {
                    if ($s.groups) { foreach ($gg in $s.groups) { foreach ($x in $gg.sensitivetypes) { "$($x.name) (min $($x.mincount), $($x.confidencelevel))" } } }
                    elseif ($s.name) { "$($s.name) (min $($s.mincount), $($s.confidencelevel))" }
                }
            }
            Note "  Rule: $($r.Name)  [Disabled $($r.Disabled)]"
            Note "    SITs: $(($sits | Select-Object -Unique) -join '; ')"
            Note "    AccessScope $($r.AccessScope) | BlockAccess $($r.BlockAccess) | BlockAccessScope $($r.BlockAccessScope) | NotifyUser $(@($r.NotifyUser) -join ',') | NotifyAllowOverride $(@($r.NotifyAllowOverride) -join ',') | IncidentReport $(@($r.GenerateIncidentReport).Count -gt 0) | ReportSeverity $($r.ReportSeverityLevel)"
            $log.Add(($r | Format-List | Out-String -Width 300))
        }
    }
}
finally {
    Disconnect-ExchangeOnline -Confirm:$false
    $log | Set-Content $out
}
