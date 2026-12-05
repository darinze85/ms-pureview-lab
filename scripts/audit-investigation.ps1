# Read-only (Topic 10): answers "who shared, who downloaded, who deleted" a test file from the unified audit log.
#   - Searches with Search-UnifiedAuditLog (-FreeText on the file name) from a start time to now.
#   - Audit events arrive with a delay, so it re-searches every 5 minutes until all three answers are found,
#     or until the time limit, all in ONE sign-in.
#   - Exports every matching record to private/audit-investigation.csv (git-ignored; holds full URLs and UPNs).
#   - Console shows a short summary; any account on the tenant's Microsoft-issued domain is printed as [lab admin].
# Run from macOS with: pwsh ./scripts/audit-investigation.ps1   (one sign-in: Exchange Online)
# Changes nothing.
param(
    [string]$FileName = 'Audit-Test-Project-Falcon.txt',
    [datetime]$StartUtc = '2026-12-04T19:20:00Z',
    [int]$MaxMinutes = 75
)
Import-Module ExchangeOnlineManagement
$csv = Join-Path $PSScriptRoot '..' 'private' 'audit-investigation.csv'
$txt = Join-Path $PSScriptRoot '..' 'private' 'audit-investigation.txt'
$log = [System.Collections.Generic.List[string]]::new()
function Note($text) { $text; $log.Add([string]$text) }
function Mask($s) { if ($s -match 'onmicrosoft\.com') { '[lab admin]' } else { $s } }

$questions = [ordered]@{
    'Who shared it?'     = 'SharingInvitationCreated', 'AddedToSecureLink', 'SharingSet', 'AnonymousLinkCreated', 'CompanyLinkCreated', 'SecureLinkCreated'
    'Who downloaded it?' = 'FileDownloaded', 'FileSyncDownloadedFull'
    'Who deleted it?'    = 'FileDeleted', 'FileRecycled', 'FileDeletedFirstStageRecycleBin'
}

Connect-ExchangeOnline -ShowBanner:$false
try {
    Note "Audit ingestion at start: $((Get-AdminAuditLogConfig).UnifiedAuditLogIngestionEnabled)  ($((Get-Date).ToUniversalTime().ToString('u')))"
    $deadline = (Get-Date).AddMinutes($MaxMinutes)
    do {
        # End time = now (not in the future). Three query shapes, because the first run returned
        # "Sync Search mode ... BadRequest" with -FreeText; each result is filtered to the file name client-side.
        $end = (Get-Date).ToUniversalTime()
        $allOps = $questions.Values | ForEach-Object { $_ }
        $shapes = [ordered]@{
            'A: -FreeText'                         = @{ FreeText = $FileName }
            'B: -RecordType SharePointFileOperation' = @{ RecordType = 'SharePointFileOperation' }
            'C: -Operations (share/download/delete)' = @{ Operations = $allOps }
        }
        $recs = @()
        foreach ($name in $shapes.Keys) {
            $p = $shapes[$name]
            $w = $null
            try {
                $got = @(Search-UnifiedAuditLog -StartDate $StartUtc.ToUniversalTime() -EndDate $end -ResultSize 1000 @p -ErrorAction Stop -WarningVariable w -WarningAction SilentlyContinue)
                $mine = @($got | Where-Object { $_.AuditData -like "*$FileName*" })
                Note ("  {0}: {1} records, {2} about the file{3}" -f $name, $got.Count, $mine.Count, $(if ($w) { "; warning: $($w[0])" } else { '' }))
                $recs += $mine
            } catch { Note "  ${name}: failed: $($_.Exception.Message)" }
        }
        $recs = @($recs | Sort-Object Identity -Unique)
        $ops = $recs | ForEach-Object Operations | Sort-Object -Unique
        Note ("{0:u}  {1} records; operations: {2}" -f (Get-Date).ToUniversalTime(), $recs.Count, ($ops -join ', '))
        $missing = @(foreach ($q in $questions.Keys) { if (-not ($ops | Where-Object { $_ -in $questions[$q] })) { $q } })
        if ($missing.Count -eq 0) { break }
        if ((Get-Date) -ge $deadline) { Note "Time limit reached. Still missing: $($missing -join '; ')"; break }
        Note "  Still missing: $($missing -join '; '). Waiting 5 minutes (audit ingestion delay)..."
        Start-Sleep -Seconds 300
    } while ($true)

    Note ""
    Note "All matching records (UTC):"
    foreach ($r in $recs | Sort-Object CreationDate) {
        $d = $r.AuditData | ConvertFrom-Json
        $target = if ($d.TargetUserOrGroupName) { " -> $(Mask $d.TargetUserOrGroupName)" } else { '' }
        Note ("  {0:u}  {1,-28} by {2}{3}  ({4}, client IP {5})" -f $r.CreationDate.ToUniversalTime(), $r.Operations, (Mask $r.UserIds), $target, $d.Workload, $d.ClientIP)
    }
    Note ""
    foreach ($q in $questions.Keys) {
        $hit = $recs | Where-Object { $_.Operations -in $questions[$q] } | Sort-Object CreationDate
        if ($hit) {
            $answer = ($hit | ForEach-Object { "{0} at {1:HH:mm:ss} ({2})" -f (Mask $_.UserIds), $_.CreationDate.ToUniversalTime(), $_.Operations }) -join '; '
        } else { $answer = '(no record found)' }
        Note "$q  $answer"
    }
    $recs | Select-Object CreationDate, UserIds, Operations, RecordType, AuditData | Export-Csv -NoTypeInformation -Path $csv
    Note "Exported $($recs.Count) records to private/audit-investigation.csv"
    Note "Audit ingestion at end: $((Get-AdminAuditLogConfig).UnifiedAuditLogIngestionEnabled)  ($((Get-Date).ToUniversalTime().ToString('u')))"
}
finally {
    Disconnect-ExchangeOnline -Confirm:$false
    $log | Set-Content $txt
}
