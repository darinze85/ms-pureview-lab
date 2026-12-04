# Read-only: checks the Topic 4 objects (site label, its publishing policy, the auto-labeling policy)
# and the unified audit log setting.
# Run from macOS with: pwsh ./scripts/check-topic4.ps1
# Two sign-ins: Security & Compliance PowerShell, then Exchange Online. Changes nothing.
# Full output (which includes tenant-specific values) goes to private/topic4-check.txt only.
Import-Module ExchangeOnlineManagement
$out = Join-Path $PSScriptRoot '..' 'private' 'topic4-check.txt'
$log = @("Checked (UTC): $((Get-Date).ToUniversalTime().ToString('u'))")

Connect-IPPSSession -ShowBanner:$false
try {
    $label = Get-Label -Identity 'Lab Site - Internal Only' -ErrorAction SilentlyContinue
    "== Site label =="
    if ($label) {
        $v = [pscustomobject]@{
            DisplayName = $label.DisplayName
            Priority    = $label.Priority
            Scope       = ($label.ContentType -join ', ')
            Actions     = ($label.LabelActions | ForEach-Object { ($_ | ConvertFrom-Json).Type }) -join ', '
        }
        $v | Format-List
        $log += ($label | Format-List DisplayName, Priority, ContentType, LabelActions | Out-String -Width 300)
    } else { "(label not found)" }

    $pol = Get-LabelPolicy -Identity 'Lab Site Label Policy' -ErrorAction SilentlyContinue
    "== Lab Site Label Policy =="
    if ($pol) {
        [pscustomobject]@{
            Labels             = ($pol.Labels -join ', ')
            GroupLocations     = ($pol.ModernGroupLocation.DisplayName -join ', ')
            UserLocations      = @($pol.ExchangeLocation).Count
            DistributionStatus = $pol.DistributionStatus
            WhenCreatedUTC     = $pol.WhenCreatedUTC
        } | Format-List
        $log += ($pol | Format-List | Out-String -Width 300)
    } else { "(policy not found)" }

    $auto = Get-AutoSensitivityLabelPolicy -Identity 'Lab Auto-label - Employee ID' -ErrorAction SilentlyContinue
    "== Lab Auto-label - Employee ID =="
    if ($auto) {
        [pscustomobject]@{
            Mode               = $auto.Mode
            ApplySensitivityLabel = $auto.ApplySensitivityLabel
            SharePointSites    = @($auto.SharePointLocation).Count
            OneDriveAccounts   = @($auto.OneDriveLocation).Count
            DistributionStatus = $auto.DistributionStatus
            WhenCreatedUTC     = $auto.WhenCreatedUTC
        } | Format-List
        $log += ($auto | Format-List | Out-String -Width 300)
        $rules = Get-AutoSensitivityLabelRule -Policy $auto.Name -ErrorAction SilentlyContinue
        $log += ($rules | Format-List | Out-String -Width 300)
        "Rules: $(($rules.Name) -join ', ')"
    } else { "(auto-labeling policy not found)" }
}
finally { Disconnect-ExchangeOnline -Confirm:$false }

Connect-ExchangeOnline -ShowBanner:$false
try {
    $a = Get-AdminAuditLogConfig
    "== Unified audit log =="
    "UnifiedAuditLogIngestionEnabled: $($a.UnifiedAuditLogIngestionEnabled)"
    $log += "UnifiedAuditLogIngestionEnabled: $($a.UnifiedAuditLogIngestionEnabled)"
}
finally { Disconnect-ExchangeOnline -Confirm:$false }

"Checked (UTC): $((Get-Date).ToUniversalTime().ToString('u'))"
$log | Set-Content $out
