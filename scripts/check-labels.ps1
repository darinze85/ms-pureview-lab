# Read-only: lists sensitivity labels and the lab label policy, with distribution status.
# Run from macOS with: pwsh ./scripts/check-labels.ps1
# Uses Security & Compliance PowerShell (Connect-IPPSSession). Changes nothing.
# Full output (which includes tenant-specific values) goes to private/labels-check.txt only.
Import-Module ExchangeOnlineManagement
Connect-IPPSSession -ShowBanner:$false
try {
    $labels = Get-Label | Sort-Object Priority
    $view = $labels | Select-Object Priority, DisplayName,
        @{n='Group';     e={ $_.ParentLabelDisplayName }},
        @{n='IsGroup';   e={ $_.IsLabelGroup }},
        @{n='Scope';     e={ $_.ContentType }},
        @{n='Actions';   e={ ($_.LabelActions | ForEach-Object { ($_ | ConvertFrom-Json).Type }) -join ', ' }}
    "== Sensitivity labels (lowest priority first) =="
    $view | Format-Table -AutoSize

    $pol = Get-LabelPolicy -Identity 'Lab Label Policy - Pilot' -ErrorAction SilentlyContinue
    "== Lab Label Policy - Pilot =="
    if ($pol) {
        [pscustomobject]@{
            Name               = $pol.Name
            Priority           = $pol.Priority
            Labels             = ($pol.Labels -join ', ')
            GroupLocations     = ($pol.ModernGroupLocation.DisplayName -join ', ')
            Settings           = ($pol.Settings -join '; ')
            DistributionStatus = $pol.DistributionStatus
            WhenCreatedUTC     = $pol.WhenCreatedUTC
            WhenChangedUTC     = $pol.WhenChangedUTC
        } | Format-List
    } else { "(policy not found)" }

    $out = Join-Path $PSScriptRoot '..' 'private' 'labels-check.txt'
    @(
        "Checked (UTC): $((Get-Date).ToUniversalTime().ToString('u'))"
        ($view | Format-Table -AutoSize | Out-String -Width 200)
        ($labels | Where-Object DisplayName -in 'Lab Internal','Standard','Guests Blocked','Lab Confidential' |
            Format-List DisplayName, Name, Guid, ParentId, Priority, ContentType, LabelActions |
            Out-String -Width 200)
        ($pol | Format-List | Out-String -Width 200)
    ) | Set-Content $out
}
finally {
    Disconnect-ExchangeOnline -Confirm:$false
}
