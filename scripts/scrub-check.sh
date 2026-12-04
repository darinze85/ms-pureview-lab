#!/bin/zsh
# Fails if anything tenant-identifying is in the repo. Run before every push.
# Patterns live in private/scrub-patterns.txt (git-ignored, one regex per line).
cd "$(dirname "$0")/.."
[[ -f private/scrub-patterns.txt ]] || { echo "Missing private/scrub-patterns.txt"; exit 2; }
if git ls-files -co --exclude-standard | grep -v '^screenshots/' | xargs grep -EIin -f private/scrub-patterns.txt; then
  echo "SCRUB CHECK FAILED: remove the matches above"; exit 1
fi
echo "Scrub check passed (text files). Check screenshots by eye."
