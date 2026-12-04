# Topic 5: switches 'Lab DLP - Payment cards' between simulation and enforcement, then reads it back.
# Run from macOS with: pwsh ./scripts/set-dlp-mode.ps1 -Mode Enable
#   Modes: TestWithNotifications (simulation + policy tips), TestWithoutNotifications (silent simulation), Enable (enforce), Disable
# One sign-in: Security & Compliance PowerShell.
param([ValidateSet('TestWithNotifications','TestWithoutNotifications','Enable','Disable')][string]$Mode = 'Enable')
Import-Module ExchangeOnlineManagement
$policyName = 'Lab DLP - Payment cards'
Connect-IPPSSession -ShowBanner:$false
try {
    "Before: $((Get-DlpCompliancePolicy -Identity $policyName).Mode)"
    Set-DlpCompliancePolicy -Identity $policyName -Mode $Mode
    $p = Get-DlpCompliancePolicy -Identity $policyName
    "After:  $($p.Mode) | DistributionStatus $($p.DistributionStatus)"
    "Changed (UTC): $((Get-Date).ToUniversalTime().ToString('u'))"
}
finally { Disconnect-ExchangeOnline -Confirm:$false }
