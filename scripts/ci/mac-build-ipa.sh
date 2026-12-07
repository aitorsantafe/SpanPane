#!/usr/bin/env bash
set -eo pipefail

export PATH="/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin:$PATH"

PROJECT_DIR="${1:-$HOME/proyectos/SpanPane}"
SKIP_TESTS="${SKIP_TESTS:-0}"

cd "$PROJECT_DIR"
tr -d '\r' < scripts/ci/build-ipa.sh > scripts/ci/build-ipa.unix.sh
mv scripts/ci/build-ipa.unix.sh scripts/ci/build-ipa.sh
chmod +x scripts/ci/build-ipa.sh

bash scripts/ci/build-ipa.sh prep
bash scripts/ci/build-ipa.sh xcodegen
if [ "$SKIP_TESTS" != "1" ]; then
    bash scripts/ci/build-ipa.sh test
fi
bash scripts/ci/build-ipa.sh package
