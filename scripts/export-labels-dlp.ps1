# Topic 15: read-only report. Exports sensitivity labels, label policies, DLP policies and DLP rules to CSV.
# Uses only Get-* cmdlets: it changes nothing in the tenant.
# Run from macOS with: pwsh ./scripts/export-labels-dlp.ps1   (one sign-in: Security & Compliance, interactive browser)
#
# Two sets of files:
#   private/exports/   full CSVs, including GUIDs, the tenant domain and account names (git-ignored, never published)
#   exports/           the same reports with only the columns that are safe to publish, and the
#                      Microsoft-issued domain and any e-mail address replaced (committed with git add -f, as *.csv is ignored)
# A run log, including how the session signed in, is written to private/exports/export-log.txt.
Import-Module ExchangeOnlineManagement
$root    = Join-Path $PSScriptRoot '..'
$private = Join-Path $root 'private' 'exports'
$public  = Join-Path $root 'exports'
New-Item -ItemType Directory -Force -Path $private, $public | Out-Null
$log = [System.Collections.Generic.List[string]]::new()
function Note($text) { $text; $log.Add([string]$text) }

# Masks anything that identifies the tenant or a person's address; keeps the test domain blanny.us.
function Hide-TenantInfo([string]$s) {
    if (-not $s) { return $s }
    $s = $s -replace '[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.onmicrosoft\.com', '[lab admin]'
    $s = $s -replace '[A-Za-z0-9-]+\.onmicrosoft\.com', '[tenant]'
    $s = $s -replace '[A-Za-z0-9._%+-]+@(?!blanny\.us\b)[A-Za-z0-9.-]+\.[A-Za-z]{2,}', '[external address]'
    $s = $s -replace 'https://[A-Za-z0-9-]+(-my)?\.sharepoint\.com[^\s,;]*', '[SharePoint URL]'
    $s = $s -replace '[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}', '[id]'
    $s
}
function Join-Clean($items) { Hide-TenantInfo (($items | ForEach-Object { "$_" }) -join '; ') }

$t0 = Get-Date
Connect-IPPSSession -ShowBanner:$false
try {
    Note "Started (UTC): $($t0.ToUniversalTime().ToString('u'))"
    Note "PowerShell $($PSVersionTable.PSVersion) on $([System.Runtime.InteropServices.RuntimeInformation]::OSDescription) ($([System.Runtime.InteropServices.RuntimeInformation]::OSArchitecture))"
    Note "Module: ExchangeOnlineManagement $((Get-Module ExchangeOnlineManagement).Version)"
    $c = Get-ConnectionInformation | Select-Object -First 1
    Note "Connection: state $($c.State) | certificate auth $($c.CertificateAuthentication) | token status $($c.TokenStatus) | token expires (UTC) $($c.TokenExpiryTimeUTC) | endpoint host $(([uri]$c.ConnectionUri).Host)"

    # 1. Sensitivity labels
    $labels = Get-Label | Sort-Object Priority
    $labels | Export-Csv (Join-Path $private 'sensitivity-labels.csv')
    $labels | ForEach-Object {
        [pscustomobject]@{
            Priority    = $_.Priority
            DisplayName = $_.DisplayName
            ParentLabel = $_.ParentLabelDisplayName
            IsLabelGroup = $_.IsLabelGroup
            Scope       = $_.ContentType
            Actions     = (($_.LabelActions | ForEach-Object { ($_ | ConvertFrom-Json).Type }) -join '; ')
            Disabled    = $_.Disabled
            WhenCreatedUTC = $_.WhenCreatedUTC
        }
    } | Export-Csv (Join-Path $public 'sensitivity-labels.csv')
    Note "Sensitivity labels: $($labels.Count)"

    # 2. Label policies
    $lp = Get-LabelPolicy
    $lp | Export-Csv (Join-Path $private 'label-policies.csv')
    $lp | ForEach-Object {
        [pscustomobject]@{
            Name      = $_.Name
            Priority  = $_.Priority
            # Labels are stored as names or as GUIDs, depending on how the policy was made; show names.
            Labels    = Hide-TenantInfo (($_.Labels | ForEach-Object { $id = $_; $m = $labels | Where-Object { $_.Guid -eq $id -or $_.ImmutableId -eq $id -or $_.Name -eq $id } | Select-Object -First 1; if ($m) { if ($m.ParentLabelDisplayName) { "$($m.ParentLabelDisplayName)/$($m.DisplayName)" } else { $m.DisplayName } } else { $id } }) -join '; ')
            Groups    = Join-Clean $_.ModernGroupLocation.DisplayName
            Exchange  = Join-Clean $_.ExchangeLocation.DisplayName
            Mode      = $_.Mode
            DistributionStatus = $_.DistributionStatus
            WhenCreatedUTC = $_.WhenCreatedUTC
        }
    } | Export-Csv (Join-Path $public 'label-policies.csv')
    Note "Label policies: $($lp.Count)"

    # 3. DLP policies
    $dp = Get-DlpCompliancePolicy | Sort-Object Priority
    $dp | Export-Csv (Join-Path $private 'dlp-policies.csv')
    $dp | ForEach-Object {
        [pscustomobject]@{
            Priority  = $_.Priority
            Name      = $_.Name
            Mode      = $_.Mode
            Enabled   = $_.Enabled
            Workload  = $_.Workload
            Exchange  = Join-Clean $_.ExchangeLocation.DisplayName
            # Returned as JSON text per group; keep the display name only.
            ExchangeSenderMemberOf = Join-Clean ($_.ExchangeSenderMemberOf | ForEach-Object { try { ($_ | ConvertFrom-Json).DisplayName } catch { $_ } })
            SharePoint = Join-Clean $_.SharePointLocation.DisplayName
            OneDrive  = Join-Clean $_.OneDriveLocation.DisplayName
            Teams     = Join-Clean $_.TeamsLocation.DisplayName
            Endpoint  = Join-Clean $_.EndpointDlpLocation.DisplayName
            DistributionStatus = $_.DistributionStatus
            WhenCreatedUTC = $_.WhenCreatedUTC
        }
    } | Export-Csv (Join-Path $public 'dlp-policies.csv')
    Note "DLP policies: $($dp.Count)"

    # 4. DLP rules
    $dr = Get-DlpComplianceRule
    $dr | Export-Csv (Join-Path $private 'dlp-rules.csv')
    $dr | ForEach-Object {
        $sits = $_.ContentContainsSensitiveInformation | ForEach-Object {
            if ($_ -is [hashtable]) { $_['name'] } elseif ($_.name) { $_.name } else { "$_" }
        }
        [pscustomobject]@{
            Policy    = $_.ParentPolicyName
            Rule      = $_.Name
            Priority  = $_.Priority
            Disabled  = $_.Disabled
            SensitiveInfoTypes = Join-Clean ($sits | Select-Object -Unique)
            AccessScope = $_.AccessScope
            BlockAccess = $_.BlockAccess
            BlockAccessScope = $_.BlockAccessScope
            NotifyUser  = Join-Clean $_.NotifyUser
            NotifyAllowOverride = Join-Clean $_.NotifyAllowOverride
            ReportSeverityLevel = $_.ReportSeverityLevel
            GenerateIncidentReport = Join-Clean $_.GenerateIncidentReport
            HasException = [bool]$_.ExceptIfContentContainsSensitiveInformation
        }
    } | Export-Csv (Join-Path $public 'dlp-rules.csv')
    Note "DLP rules: $($dr.Count)"

    # Final check: nothing tenant-specific in the publishable files.
    $leaks = Get-ChildItem $public -Filter *.csv | Select-String -Pattern 'onmicrosoft|sharepoint\.com|@gmail|[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}'
    if ($leaks) { Note "WARNING: $($leaks.Count) line(s) in exports/ still look tenant-specific; check before committing." }
    else { Note "Publishable CSVs checked: no tenant domain, SharePoint URL, Gmail address or GUID found." }
    Note "Finished (UTC): $((Get-Date).ToUniversalTime().ToString('u')) ($([int]((Get-Date) - $t0).TotalSeconds) s including sign-in)"
}
catch { Note "FAILED: $($_.Exception.Message)" }
finally {
    Disconnect-ExchangeOnline -Confirm:$false
    $log | Set-Content (Join-Path $private 'export-log.txt')
}
