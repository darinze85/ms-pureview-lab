# Topic 11 cleanup: removes the eDiscovery case hold, first in the lab exit order (holds override retention and block deletion).
#   1. Reads the hold and its rule (before).
#   2. Remove-CaseHoldPolicy. The first attempt (2026-12-06 00:07 UTC) failed with
#      "Policy ... failed to be deployed ... retry the policy operation after some time", because the hold itself had never
#      deployed (DistributionStatus Error, PolicySyncTimeout). So on failure: Set-CaseHoldPolicy -RetryDistribution, wait,
#      remove again; if the policy is left in PendingDeletion, Remove-CaseHoldPolicy -ForceDeletion.
#   3. Polls until the policy is gone, for up to 30 minutes.
#   Also (read-only, same sign-in): Exchange Online membership of the HR Team group, for the Topic 8/9 tests.
# The case, searches and export are kept for now (removed at the end of the lab, after the hold).
# Run from macOS with: pwsh ./scripts/remove-hold.ps1   (one interactive sign-in; the second connection reuses the token)
# Full output goes to private/remove-hold.txt.
Import-Module ExchangeOnlineManagement
$out  = Join-Path $PSScriptRoot '..' 'private' 'remove-hold.txt'
$log  = [System.Collections.Generic.List[string]]::new()
function Note($text) { $text; $log.Add([string]$text) }
function Utc { (Get-Date).ToUniversalTime().ToString('u') }
function Mask([string]$s) { $s -replace '[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.onmicrosoft\.com', '[lab admin]' }
$case = 'Lab - Topic 11 card data investigation'
$hold = 'Lab - Topic 11 hold (Daniel)'
function Get-Hold { Get-CaseHoldPolicy -Identity $hold -Case $case -ErrorAction SilentlyContinue }

Connect-IPPSSession -ShowBanner:$false
try {
    Note "Started (UTC): $(Utc)"
    $p = Get-Hold
    if (-not $p) { Note "Hold not found: nothing to remove" }
    else {
        Note "Before: Enabled $($p.Enabled) | Mode $($p.Mode) | DistributionStatus $($p.DistributionStatus)"
        $removed = $false
        foreach ($attempt in 1..3) {
            $p = Get-Hold
            if (-not $p) { $removed = $true; break }
            try {
                if ($p.Mode -eq 'PendingDeletion') {
                    # "A case hold policy that contains rules can't be force deleted" (2026-12-06 00:11): rule first.
                    $rule = Get-CaseHoldRule -Policy $hold -ErrorAction SilentlyContinue
                    if ($rule) { Remove-CaseHoldRule -Identity $rule.Name -Confirm:$false -ErrorAction Stop; Note "  Removed rule '$($rule.Name)' at $(Utc)" }
                    Remove-CaseHoldPolicy -Identity $hold -ForceDeletion -Confirm:$false -ErrorAction Stop
                    Note "Attempt ${attempt}: policy was PendingDeletion; Remove-CaseHoldPolicy -ForceDeletion sent at $(Utc)"
                } else {
                    Remove-CaseHoldPolicy -Identity $hold -Confirm:$false -ErrorAction Stop
                    Note "Attempt ${attempt}: Remove-CaseHoldPolicy sent at $(Utc)"
                }
                $removed = $true; break
            } catch {
                Note "Attempt ${attempt} failed: $(Mask $_.Exception.Message)"
                try { Set-CaseHoldPolicy -Identity $hold -RetryDistribution -ErrorAction Stop; Note "  RetryDistribution sent at $(Utc)" }
                catch { Note "  RetryDistribution failed: $(Mask $_.Exception.Message)" }
                Start-Sleep -Seconds 120
            }
        }
        $t0 = Get-Date
        do {
            $p = Get-Hold
            if (-not $p) { break }
            Note "  $(Utc)  still listed: Mode $($p.Mode) | DistributionStatus $($p.DistributionStatus)"
            if ($p.Mode -eq 'PendingDeletion' -and ((Get-Date) - $t0).TotalMinutes -ge 10) {
                try {
                    $rule = Get-CaseHoldRule -Policy $hold -ErrorAction SilentlyContinue
                    if ($rule) { Remove-CaseHoldRule -Identity $rule.Name -Confirm:$false -ErrorAction Stop; Note "  Removed rule '$($rule.Name)' at $(Utc)" }
                    Remove-CaseHoldPolicy -Identity $hold -ForceDeletion -Confirm:$false -ErrorAction Stop; Note "  ForceDeletion sent at $(Utc)"
                }
                catch { Note "  ForceDeletion failed: $(Mask $_.Exception.Message)" }
            }
            Start-Sleep -Seconds 60
        } while (((Get-Date) - $t0).TotalMinutes -lt 30)
        if (-not (Get-Hold)) { Note "Hold policy gone at $(Utc)" } else { Note "Still listed after 30 minutes; recheck later" }
    }
    Note "Holds left in the case: $(@(Get-CaseHoldPolicy -Case $case -ErrorAction SilentlyContinue).Count)"
}
catch { Note "FAILED: $(Mask $_.Exception.Message)" }
finally { Disconnect-ExchangeOnline -Confirm:$false }

# Read-only: is Daniel in the HR Team group (Topic 8/9 tests)?
Connect-ExchangeOnline -ShowBanner:$false
try {
    foreach ($type in 'Owners', 'Members') {
        $l = Get-UnifiedGroupLinks -Identity 'HR Team' -LinkType $type
        Note "HR Team ${type}: $((@($l) | ForEach-Object { if ("$($_.PrimarySmtpAddress)" -match 'onmicrosoft\.com') { '[lab admin]' } else { $_.PrimarySmtpAddress } }) -join ', ')"
    }
    Note "Finished (UTC): $(Utc)"
}
catch { Note "Group check FAILED: $(Mask $_.Exception.Message)" }
finally {
    Disconnect-ExchangeOnline -Confirm:$false
    $log | Set-Content $out
}
