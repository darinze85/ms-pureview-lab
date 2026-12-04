# Turns on sensitivity labels for Microsoft 365 groups, Teams and SharePoint sites (container labels).
#   Step 1: Entra group setting EnableMIPLabels = True (Microsoft Graph, Directory.ReadWrite.All)
#   Step 2: Execute-AzureAdLabelSync (Security & Compliance PowerShell), so Entra gets the label list
# Run from macOS with: pwsh ./scripts/enable-container-labels.ps1
# Reads the current value first and only changes it if it isn't already True.
# To undo step 1, set EnableMIPLabels back to False on the same settings object.
# At the Graph consent prompt, leave "Consent on behalf of your organization" UNTICKED.
Import-Module Microsoft.Graph.Authentication
Connect-MgGraph -Scopes 'Directory.ReadWrite.All' -NoWelcome
try {
    $base = 'https://graph.microsoft.com/v1.0'
    $tmpl = (Invoke-MgGraphRequest GET "$base/groupSettingTemplates").value |
        Where-Object displayName -eq 'Group.Unified'
    $set  = (Invoke-MgGraphRequest GET "$base/groupSettings").value |
        Where-Object displayName -eq 'Group.Unified'

    if (-not $set) {
        "No Group.Unified settings object yet: creating one from the template with EnableMIPLabels = True"
        $values = foreach ($d in $tmpl.values) {
            @{ name = $d.name; value = $(if ($d.name -eq 'EnableMIPLabels') { 'True' } else { $d.defaultValue }) }
        }
        Invoke-MgGraphRequest POST "$base/groupSettings" -Body (@{ templateId = $tmpl.id; values = @($values) } | ConvertTo-Json -Depth 5) | Out-Null
    }
    else {
        $cur = ($set.values | Where-Object name -eq 'EnableMIPLabels').value
        "EnableMIPLabels before: $cur"
        if ($cur -ne 'True') {
            $values = foreach ($v in $set.values) {
                @{ name = $v.name; value = $(if ($v.name -eq 'EnableMIPLabels') { 'True' } else { $v.value }) }
            }
            Invoke-MgGraphRequest PATCH "$base/groupSettings/$($set.id)" -Body (@{ values = @($values) } | ConvertTo-Json -Depth 5) | Out-Null
            "Updated EnableMIPLabels to True"
        }
    }
    $after = (Invoke-MgGraphRequest GET "$base/groupSettings").value | Where-Object displayName -eq 'Group.Unified'
    "EnableMIPLabels after: $(($after.values | Where-Object name -eq 'EnableMIPLabels').value)"
}
finally { Disconnect-MgGraph | Out-Null }

Import-Module ExchangeOnlineManagement
Connect-IPPSSession -ShowBanner:$false
try {
    Execute-AzureAdLabelSync
    "Execute-AzureAdLabelSync: ran OK"
}
catch { "Execute-AzureAdLabelSync said: $($_.Exception.Message)" }
finally {
    "Checked (UTC): $((Get-Date).ToUniversalTime().ToString('u'))"
    Disconnect-ExchangeOnline -Confirm:$false
}
