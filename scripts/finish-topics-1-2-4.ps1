# Finishing steps for Topics 1, 2 and 4, done in PowerShell (the Purview portal was returning HTTP 503).
#   Topic 1: first unified audit log search (read-only)
#   Topic 2: Content explorer and Activity explorer data (read-only)
#   Topic 4: create the auto-labeling policy in SIMULATION, and apply the site label to the HR Team group
# Run from macOS with: pwsh ./scripts/finish-topics-1-2-4.ps1
# Two sign-ins: Exchange Online, then Security & Compliance PowerShell.
# Console output leaves out tenant-specific values; the full output goes to private/finish-1-2-4.txt only.
Import-Module ExchangeOnlineManagement
$out = Join-Path $PSScriptRoot '..' 'private' 'finish-1-2-4.txt'
$log = [System.Collections.Generic.List[string]]::new()
function Note($text) { $text; $log.Add([string]$text) }
function Keep($obj)  { $log.Add(($obj | Format-List | Out-String -Width 300)) }
Note "Started (UTC): $((Get-Date).ToUniversalTime().ToString('u'))"

Connect-ExchangeOnline -ShowBanner:$false
Connect-IPPSSession -ShowBanner:$false
try {
    # ---------- Topic 1: first audit search ----------
    Note "`n== Topic 1: Search-UnifiedAuditLog, last 2 days =="
    $end = (Get-Date).ToUniversalTime(); $start = $end.AddDays(-2)
    try {
        $recs = Search-UnifiedAuditLog -StartDate $start -EndDate $end -ResultSize 1000 -ErrorAction Stop
        Note "Records returned: $(@($recs).Count)"
        if ($recs) {
            Note "Earliest: $(($recs | Sort-Object CreationDate | Select-Object -First 1).CreationDate)  Latest: $(($recs | Sort-Object CreationDate | Select-Object -Last 1).CreationDate)"
            Note "By record type:"
            $recs | Group-Object RecordType | Sort-Object Count -Descending | Select-Object -First 10 |
                ForEach-Object { Note ("  {0,-30} {1}" -f $_.Name, $_.Count) }
            Note "Top operations:"
            $recs | Group-Object Operations | Sort-Object Count -Descending | Select-Object -First 10 |
                ForEach-Object { Note ("  {0,-30} {1}" -f $_.Name, $_.Count) }
            $log.Add(($recs | Select-Object -First 20 CreationDate, UserIds, RecordType, Operations | Format-Table -AutoSize | Out-String -Width 300))
        }
    } catch { Note "Search-UnifiedAuditLog failed: $($_.Exception.Message)" }

    # ---------- Topic 2: Content explorer ----------
    Note "`n== Topic 2: Content explorer (Export-ContentExplorerData) =="
    foreach ($sit in 'Lab - Employee ID', 'Credit Card Number', 'U.S. Social Security Number (SSN)') {
        foreach ($wl in 'OneDrive', 'SharePoint') {
            try {
                $r = Export-ContentExplorerData -TagType SensitiveInformationType -TagName $sit -Workload $wl -PageSize 100 -ErrorAction Stop
                $meta = $r | Select-Object -First 1
                $items = @($r | Select-Object -Skip 1)
                $names = ($items | ForEach-Object { $_.FileName ?? $_.Name } | Sort-Object -Unique) -join ', '
                Note ("  {0,-36} {1,-10} total {2}  {3}" -f $sit, $wl, $meta.TotalCount, $names)
                $log.Add(($items | Format-List | Out-String -Width 300))
            } catch { Note ("  {0,-36} {1,-10} failed: {2}" -f $sit, $wl, $_.Exception.Message) }
        }
    }

    # ---------- Topic 2: Activity explorer ----------
    Note "`n== Topic 2: Activity explorer (Export-ActivityExplorerData), last 2 days =="
    try {
        $a = Export-ActivityExplorerData -StartTime $start.ToString('MM/dd/yyyy HH:mm:ss') -EndTime $end.ToString('MM/dd/yyyy HH:mm:ss') -OutputFormat Json -PageSize 500 -ErrorAction Stop
        Note "RecordCount: $($a.RecordCount)"
        if ($a.ResultData) {
            $rows = $a.ResultData | ConvertFrom-Json
            $rows | Group-Object Activity | Sort-Object Count -Descending |
                ForEach-Object { Note ("  {0,-30} {1}" -f $_.Name, $_.Count) }
            $log.Add(($rows | Select-Object -First 20 Happened, Activity, Workload, FileName, SensitivityLabel | Format-Table -AutoSize | Out-String -Width 300))
        }
    } catch { Note "Export-ActivityExplorerData failed: $($_.Exception.Message)" }

    # ---------- Topic 4: look up the objects ----------
    Note "`n== Topic 4 =="
    $siteLabel = Get-Label -Identity 'Lab Site - Internal Only'
    $parent    = Get-Label | Where-Object DisplayName -eq 'Lab Confidential' | Select-Object -First 1
    $std       = Get-Label | Where-Object { $_.DisplayName -eq 'Standard' -and $_.ParentId -eq $parent.ImmutableId } | Select-Object -First 1
    $sitePol   = Get-LabelPolicy -Identity 'Lab Site Label Policy'
    Note "Site label policy DistributionStatus: $($sitePol.DistributionStatus)"
    Note "Auto-label target label found: $([bool]$std) ($($parent.DisplayName)/$($std.DisplayName))"

    $hr = Get-UnifiedGroup -Identity 'HR Team'
    $hrUrl = $hr.SharePointSiteUrl
    $host_ = ([uri]$hrUrl).Host                       # <tenant>.sharepoint.com
    $odUrl = "https://$($host_ -replace '\.sharepoint\.com$', '-my.sharepoint.com')/personal/daniel_blanny_us"
    Note "HR Team before: label '$($hr.SensitivityLabel)', AllowAddGuests $($hr.AllowAddGuests), AccessType $($hr.AccessType)"
    Keep $hr

    # ---------- Topic 4: auto-labeling policy in simulation ----------
    $auto = Get-AutoSensitivityLabelPolicy -Identity 'Lab Auto-label - Employee ID' -ErrorAction SilentlyContinue
    if (-not $auto) {
        try {
            $auto = New-AutoSensitivityLabelPolicy -Name 'Lab Auto-label - Employee ID' `
                -ApplySensitivityLabel $std.ImmutableId `
                -SharePointLocation $hrUrl -OneDriveLocation $odUrl `
                -Mode TestWithoutNotifications -OverwriteLabel:$false -ErrorAction Stop
            Note "Created auto-labeling policy (simulation)."
        } catch { Note "New-AutoSensitivityLabelPolicy failed: $($_.Exception.Message)" }
    } else { Note "Auto-labeling policy already exists; not recreated." }

    if ($auto) {
        $sit = @(@{ Name = 'Lab - Employee ID'; minCount = '1'; minConfidence = '85'; maxConfidence = '100' })
        foreach ($wl in 'SharePoint', 'OneDriveForBusiness') {
            $ruleName = "Employee ID - high confidence ($wl)"
            if (-not (Get-AutoSensitivityLabelRule -Policy $auto.Name -ErrorAction SilentlyContinue | Where-Object Name -eq $ruleName)) {
                try {
                    New-AutoSensitivityLabelRule -Policy $auto.Name -Name $ruleName -Workload $wl `
                        -ContentContainsSensitiveInformation $sit -ErrorAction Stop | Out-Null
                    Note "Created rule: $ruleName"
                } catch { Note "New-AutoSensitivityLabelRule ($wl) failed: $($_.Exception.Message)" }
            }
        }
        $auto = Get-AutoSensitivityLabelPolicy -Identity $auto.Name
        Note "Auto-label policy: Mode $($auto.Mode), DistributionStatus $($auto.DistributionStatus), SharePoint sites $(@($auto.SharePointLocation).Count), OneDrive accounts $(@($auto.OneDriveLocation).Count)"
        Keep $auto
    }

    # ---------- Topic 4: apply the site label to the HR Team group ----------
    if ($hr.SensitivityLabel -ne $siteLabel.ImmutableId) {
        try {
            Set-UnifiedGroup -Identity $hr.ExternalDirectoryObjectId -SensitivityLabelId $siteLabel.ImmutableId -ErrorAction Stop
            Note "Set-UnifiedGroup: applied 'Lab Site - Internal Only' to HR Team."
        } catch { Note "Set-UnifiedGroup failed: $($_.Exception.Message)" }
    }
    Start-Sleep -Seconds 20
    $hr2 = Get-UnifiedGroup -Identity $hr.ExternalDirectoryObjectId
    Note "HR Team after: label is site label = $($hr2.SensitivityLabel -eq $siteLabel.ImmutableId), AllowAddGuests $($hr2.AllowAddGuests), AccessType $($hr2.AccessType)"
    Keep $hr2
}
finally {
    Disconnect-ExchangeOnline -Confirm:$false
    Note "`nFinished (UTC): $((Get-Date).ToUniversalTime().ToString('u'))"
    $log | Set-Content $out
}
