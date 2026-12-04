# Read-only: lists custom sensitive info types and tests sample files against them.
# Run from macOS with: pwsh ./scripts/test-sits.ps1
# Uses Security & Compliance PowerShell (Connect-IPPSSession). Changes nothing.
Import-Module ExchangeOnlineManagement
Connect-IPPSSession -ShowBanner:$false
try {
    "== Custom sensitive info types (Publisher is not Microsoft) =="
    $custom = Get-DlpSensitiveInformationType | Where-Object { $_.Publisher -ne 'Microsoft Corporation' }
    if ($custom) { $custom | Select-Object Name, Publisher, RecommendedConfidence | Format-Table -AutoSize }
    else { "(none found)" }

    $types = @('Credit Card Number', 'U.S. Social Security Number (SSN)')
    if ($custom | Where-Object Name -eq 'Lab - Employee ID') { $types += 'Lab - Employee ID' }

    $root = Join-Path $PSScriptRoot '..' 'sample-data'
    $files = 'Fake-Payment-Cards.txt', 'Fake-Employee-SSNs.txt', 'Fake-Employee-Directory.txt',
             'Control-EMP-Bin-Labels.txt', 'False-Positive-Order-Numbers.txt', 'Public-Newsletter.txt'

    $rows = foreach ($f in $files) {
        $text = Get-Content -Raw (Join-Path $root $f)
        $r = Test-DataClassification -TextToClassify $text -ClassificationNames $types
        $hits = $r.ClassificationResults
        if (-not $hits) { [pscustomobject]@{ File = $f; SIT = '(no match)'; Count = 0; Confidence = '' } }
        foreach ($h in $hits) {
            [pscustomobject]@{ File = $f; SIT = $h.ClassificationName; Count = $h.Count; Confidence = $h.ConfidenceLevel }
        }
    }
    "== Test-DataClassification results =="
    $rows | Format-Table -AutoSize
    $out = Join-Path $PSScriptRoot '..' 'private' 'sit-test-results.txt'
    $rows | Format-Table -AutoSize | Out-String -Width 200 | Set-Content $out
}
finally {
    Disconnect-ExchangeOnline -Confirm:$false
}
