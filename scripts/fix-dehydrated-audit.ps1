# Runs Enable-OrganizationCustomization explicitly, then retries turning on unified audit ingestion.
# Used when Set-AdminAuditLogConfig fails with InvalidOperationInDehydratedContextException.
# Run from macOS with: pwsh ./scripts/fix-dehydrated-audit.ps1
# Enable-OrganizationCustomization is a one-time change that can't be undone (and is harmless).
Import-Module ExchangeOnlineManagement
Connect-ExchangeOnline -ShowBanner:$false
try {
    "IsDehydrated before: $((Get-OrganizationConfig).IsDehydrated)"
    try {
        Enable-OrganizationCustomization -ErrorAction Stop
        "Enable-OrganizationCustomization: ran OK"
    }
    catch { "Enable-OrganizationCustomization said: $($_.Exception.Message)" }

    try {
        Set-AdminAuditLogConfig -UnifiedAuditLogIngestionEnabled $true -ErrorAction Stop
        "Set-AdminAuditLogConfig: ran OK"
    }
    catch { "Set-AdminAuditLogConfig said: $($_.Exception.Message)" }

    "UnifiedAuditLogIngestionEnabled now: $((Get-AdminAuditLogConfig).UnifiedAuditLogIngestionEnabled)"
    "Checked (UTC): $((Get-Date).ToUniversalTime().ToString('u'))"
}
finally {
    Disconnect-ExchangeOnline -Confirm:$false
}
