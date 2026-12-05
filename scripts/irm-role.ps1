# Topic 12: adds the signed-in lab admin to the 'Insider Risk Management' role group, so it can view
# alerts and cases (the portal said: "You currently aren't assigned to a role group that allows you to view alerts").
# A real deployment would split this into Insider Risk Management Admins / Analysts / Investigators;
# one admin in a lab does all three.
# Run from macOS with: pwsh ./scripts/irm-role.ps1   (one sign-in: Security & Compliance)
# Undo: Remove-RoleGroupMember -Identity 'InsiderRiskManagement' -Member <admin UPN> -Confirm:$false
Import-Module ExchangeOnlineManagement
Connect-IPPSSession -ShowBanner:$false
try {
    "Started (UTC): $((Get-Date).ToUniversalTime().ToString('u'))"
    $me = (Get-ConnectionInformation | Select-Object -First 1).UserPrincipalName
    try {
        Add-RoleGroupMember -Identity 'InsiderRiskManagement' -Member $me -Confirm:$false -ErrorAction Stop
        "Added the lab admin to Insider Risk Management"
    } catch {
        if ($_.Exception.Message -match 'already a member') { "Lab admin already in Insider Risk Management" } else { throw }
    }
    "Members of Insider Risk Management (Microsoft-issued domain hidden):"
    Get-RoleGroupMember -Identity 'InsiderRiskManagement' | ForEach-Object { if ("$($_.PrimarySmtpAddress)$($_.WindowsLiveID)" -match 'onmicrosoft\.com') { '  [lab admin]' } else { "  $($_.Name)" } }
    "Finished (UTC): $((Get-Date).ToUniversalTime().ToString('u'))"
}
finally { Disconnect-ExchangeOnline -Confirm:$false }
