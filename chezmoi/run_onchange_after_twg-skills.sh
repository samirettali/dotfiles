#!/bin/sh

# Link the skills twg ships into ~/.agents/skills and ~/.claude/skills. twg owns
# their content, and its upkeep job, which `twg setup` enables, refreshes it
# after a brew upgrade, so they are not copied here.

set -eu

twg=/opt/homebrew/bin/twg

if [ ! -x "$twg" ]; then
    echo "twg is not installed, skipping its skills." >&2
    exit 0
fi

"$twg" skills install --agent claude --yes
