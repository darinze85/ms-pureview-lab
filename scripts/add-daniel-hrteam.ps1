# Topics 8 and 9: adds the test user as a MEMBER (not owner) of the HR Team Microsoft 365 group,
# so he can upload files, apply retention/record labels, and show what a record blocks.
# Reads membership before and after. Run from macOS with: pwsh ./scripts/add-daniel-hrteam.ps1  (one sign-in: Exchange Online)
# Undo: Remove-UnifiedGroupLinks -Identity 'HR Team' -LinkType Members -Links daniel@blanny.us -Confirm:$false
Import-Module ExchangeOnlineManagement
$group = 'HR Team'
$user  = 'daniel@blanny.us'
function Members { (Get-UnifiedGroupLinks -Identity $group -LinkType Members | ForEach-Object PrimarySmtpAddress | Where-Object { $_ -notmatch 'onmicrosoft\.com' }) -join ', ' }
Connect-ExchangeOnline -ShowBanner:$false
try {
    "Started (UTC): $((Get-Date).ToUniversalTime().ToString('u'))"
    "Members before (lab admin hidden): $(Members)"
    Add-UnifiedGroupLinks -Identity $group -LinkType Members -Links $user -Confirm:$false
    "Members after  (lab admin hidden): $(Members)"
    "Owners include test user: $([bool](Get-UnifiedGroupLinks -Identity $group -LinkType Owners | Where-Object PrimarySmtpAddress -eq $user))"
    "Audit ingestion (for Topic 10): $((Get-AdminAuditLogConfig).UnifiedAuditLogIngestionEnabled)"
    "Finished (UTC): $((Get-Date).ToUniversalTime().ToString('u'))"
}
finally { Disconnect-ExchangeOnline -Confirm:$false }
