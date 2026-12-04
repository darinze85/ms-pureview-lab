# Topic 7: tunes the 'Cards shared outside the organization' DLP rule for a false positive.
#   False positive: a QA document holding the payment providers' PUBLISHED test card numbers
#   (4111 1111 1111 1111 and similar) was blocked from being shared, like real card data.
#   Tuning:
#     1. Create a custom SIT 'Lab - Published test card numbers' (keyword list of the well-known test numbers),
#        uploaded as a small rule package (GUIDs generated at run time).
#     2. Test both sample files against Credit Card Number and the new SIT (Test-DataClassification).
#     3. Add the new SIT to the rule as an EXCEPTION, and read the rule back before and after.
#   Also turns unified audit ingestion back on (it reverted to False again at 18:25 UTC); DLP alerts depend on it.
# Run from macOS with: pwsh ./scripts/tune-dlp-false-positive.ps1   (two sign-ins: Exchange Online, then Security & Compliance)
# Skips anything that already exists. Full output goes to private/dlp-tune.txt only.
# Undo: Set-DlpComplianceRule -Identity 'Cards shared outside the organization' -ExceptIfContentContainsSensitiveInformation $null
#       then Remove-DlpSensitiveInformationTypeRulePackage for the 'Lab test card exclusions' package.
Import-Module ExchangeOnlineManagement
$out = Join-Path $PSScriptRoot '..' 'private' 'dlp-tune.txt'
$log = [System.Collections.Generic.List[string]]::new()
function Note($text) { $text; $log.Add([string]$text) }
Note "Started (UTC): $((Get-Date).ToUniversalTime().ToString('u'))"

$ruleName = 'Cards shared outside the organization'
$sitName  = 'Lab - Published test card numbers'
$packName = 'Lab test card exclusions'
# Published test numbers (Visa, Mastercard, Amex, Discover), with and without spaces.
$testNumbers = '4111111111111111', '4012888888881881', '5555555555554444', '5105105105105100', '378282246310005', '6011111111111117'
$terms = foreach ($n in $testNumbers) {
    $n
    if ($n.Length -eq 15) { '{0} {1} {2}' -f $n.Substring(0,4), $n.Substring(4,6), $n.Substring(10) }
    else { '{0} {1} {2} {3}' -f $n.Substring(0,4), $n.Substring(4,4), $n.Substring(8,4), $n.Substring(12) }
}

Connect-ExchangeOnline -ShowBanner:$false
Connect-IPPSSession -ShowBanner:$false
try {
    # 0. Audit back on
    $before = (Get-AdminAuditLogConfig).UnifiedAuditLogIngestionEnabled
    if (-not $before) {
        try { Set-AdminAuditLogConfig -UnifiedAuditLogIngestionEnabled $true -ErrorAction Stop; Note "Audit: was False, set to True" }
        catch { Note "Audit: Set-AdminAuditLogConfig failed: $($_.Exception.Message)" }
    } else { Note "Audit: already True" }
    Note "Audit now: $((Get-AdminAuditLogConfig).UnifiedAuditLogIngestionEnabled)"

    # Before
    $r = Get-DlpComplianceRule -Identity $ruleName
    Note "BEFORE: rule exceptions (SIT) = $(if ($r.ExceptIfContentContainsSensitiveInformation) { $r.ExceptIfContentContainsSensitiveInformation | ConvertTo-Json -Compress -Depth 6 } else { '(none)' })"

    # 1. Custom SIT
    if (-not (Get-DlpSensitiveInformationType -Identity $sitName -ErrorAction SilentlyContinue)) {
        $g = { [guid]::NewGuid().ToString() }
        $entityId = & $g
        $termXml = ($terms | ForEach-Object { "          <Term>$_</Term>" }) -join "`n"
        $xml = @"
<?xml version="1.0" encoding="utf-16"?>
<RulePackage xmlns="http://schemas.microsoft.com/office/2011/mce">
  <RulePack id="$(& $g)">
    <Version major="1" minor="0" build="0" revision="0"/>
    <Publisher id="$(& $g)"/>
    <Details defaultLangCode="en-us">
      <LocalizedDetails langcode="en-us">
        <PublisherName>Purview lab</PublisherName>
        <Name>$packName</Name>
        <Description>Published payment test card numbers, used as a DLP exception</Description>
      </LocalizedDetails>
    </Details>
  </RulePack>
  <Rules>
    <Entity id="$entityId" patternsProximity="300" recommendedConfidence="85">
      <Pattern confidenceLevel="85">
        <IdMatch idRef="Keyword_lab_published_test_cards"/>
      </Pattern>
    </Entity>
    <Keyword id="Keyword_lab_published_test_cards">
      <Group matchStyle="word">
$termXml
      </Group>
    </Keyword>
    <LocalizedStrings>
      <Resource idRef="$entityId">
        <Name default="true" langcode="en-us">$sitName</Name>
        <Description default="true" langcode="en-us">Payment providers' published test card numbers (not real cards)</Description>
      </Resource>
    </LocalizedStrings>
  </Rules>
</RulePackage>
"@
        try {
            New-DlpSensitiveInformationTypeRulePackage -FileData ([System.Text.Encoding]::Unicode.GetBytes($xml)) -ErrorAction Stop | Out-Null
            Note "Created SIT '$sitName' ($($terms.Count) keyword terms)"
        } catch { Note "Rule package upload failed: $($_.Exception.Message)" }
    } else { Note "SIT '$sitName' already exists" }

    # 2. Test both files
    $root = Join-Path $PSScriptRoot '..' 'sample-data'
    foreach ($f in 'QA-Test-Cards.txt', 'Fake-Payment-Cards.txt') {
        $text = Get-Content -Raw (Join-Path $root $f)
        try {
            $res = Test-DataClassification -TextToClassify $text -ClassificationNames 'Credit Card Number', $sitName -ErrorAction Stop
            $hits = @($res.ClassificationResults)
            if (-not $hits) { Note ("  {0,-24} (no match)" -f $f) }
            foreach ($h in $hits) { Note ("  {0,-24} {1,-36} count {2}  confidence {3}" -f $f, $h.ClassificationName, $h.Count, $h.ConfidenceLevel) }
        } catch { Note "  Test-DataClassification ($f) failed: $($_.Exception.Message)" }
    }

    # 3. Exception on the rule
    if (Get-DlpSensitiveInformationType -Identity $sitName -ErrorAction SilentlyContinue) {
        try {
            Set-DlpComplianceRule -Identity $ruleName `
                -ExceptIfContentContainsSensitiveInformation @{ Name = $sitName; minCount = '1'; confidencelevel = 'High' } -Confirm:$false -ErrorAction Stop
            Note "Added exception to rule: content contains '$sitName'"
        } catch { Note "Set-DlpComplianceRule failed: $($_.Exception.Message)" }
    }
    $r = Get-DlpComplianceRule -Identity $ruleName
    Note "AFTER: rule exceptions (SIT) = $(if ($r.ExceptIfContentContainsSensitiveInformation) { $r.ExceptIfContentContainsSensitiveInformation | ConvertTo-Json -Compress -Depth 6 } else { '(none)' })"
    Note "Policy DistributionStatus: $((Get-DlpCompliancePolicy -Identity 'Lab DLP - Payment cards').DistributionStatus)"
    $log.Add(($r | Format-List | Out-String -Width 300))
}
finally {
    Disconnect-ExchangeOnline -Confirm:$false
    Note "Finished (UTC): $((Get-Date).ToUniversalTime().ToString('u'))"
    $log | Set-Content $out
}
