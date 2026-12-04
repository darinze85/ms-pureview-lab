# Turns on unified audit log ingestion, then reads the setting back.
# Run from macOS with: pwsh ./scripts/enable-audit.ps1
# Requires an account with the Audit Logs role (e.g. Organization Management / Global Admin).
Import-Module ExchangeOnlineManagement
Connect-ExchangeOnline -ShowBanner:$false
try {
    Set-AdminAuditLogConfig -UnifiedAuditLogIngestionEnabled $true
    $now = Get-AdminAuditLogConfig
    "UnifiedAuditLogIngestionEnabled after change: $($now.UnifiedAuditLogIngestionEnabled)"
}
finally {
    Disconnect-ExchangeOnline -Confirm:$false
}
