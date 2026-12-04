#!/bin/zsh
# Fails if anything tenant-identifying or personal is in the repo. Run before every push.
# Patterns live in private/scrub-patterns.txt (git-ignored, one regex per line).
# Text files are grepped; screenshots are read with macOS text recognition (scripts/ocr-screenshots.swift).
cd "$(dirname "$0")/.."
[[ -f private/scrub-patterns.txt ]] || { echo "Missing private/scrub-patterns.txt"; exit 2; }
fail=0
if git ls-files -co --exclude-standard | grep -v '^screenshots/' | xargs grep -EIin -f private/scrub-patterns.txt; then
  echo "SCRUB CHECK FAILED (text): remove the matches above"; fail=1
fi
imgs=($(git ls-files -co --exclude-standard 'screenshots/*.jpg' 'screenshots/*.png'))
if (( ${#imgs} )) && command -v swift >/dev/null; then
  hits=$(swift scripts/ocr-screenshots.swift $imgs 2>/dev/null | grep -Eif private/scrub-patterns.txt | cut -f1)
  if [[ -n $hits ]]; then
    echo "SCRUB CHECK FAILED (screenshots, OCR): blur these:"; echo $hits; fail=1
  fi
else
  echo "Screenshots not OCR-checked (swift not available). Check them by eye."
fi
(( fail )) && exit 1
echo "Scrub check passed (text files and ${#imgs} screenshots via OCR). OCR can miss small text, so still glance at new screenshots."
