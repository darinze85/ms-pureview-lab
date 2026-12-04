# Read-only: reports whether unified audit log ingestion is on.
# Run from macOS with: pwsh ./scripts/check-audit-config.ps1
# Sign-in happens in the browser (interactive auth). Changes nothing.
Import-Module ExchangeOnlineManagement
Connect-ExchangeOnline -ShowBanner:$false
try {
    $cfg  = Get-AdminAuditLogConfig
    $org  = Get-OrganizationConfig
    $result = [pscustomobject]@{
        CheckedUtc                        = (Get-Date).ToUniversalTime().ToString('u')
        UnifiedAuditLogIngestionEnabled   = $cfg.UnifiedAuditLogIngestionEnabled
        AdminAuditLogEnabled              = $cfg.AdminAuditLogEnabled
        IsDehydrated                      = $org.IsDehydrated   # True = org customization NOT yet applied
        AuditDisabled                     = $org.AuditDisabled  # mailbox auditing by default
    }
    $result | Format-List
    $out = Join-Path $PSScriptRoot '..' 'private' 'audit-config.txt'
    $result | Format-List | Out-String | Set-Content -Path $out
}
finally {
    Disconnect-ExchangeOnline -Confirm:$false
}
