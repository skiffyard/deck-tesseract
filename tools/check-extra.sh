#!/usr/bin/env bash
# SPDX-License-Identifier: LGPL-3.0-only
# SPDX-FileCopyrightText: Copyright (C) 2026 mplx <mplx@jennifer-lang.dev>
#
# The deck's own check: run the deck against the real tesseract
# (tools/tesseract-gate.j) in throwaway containers built from tools/gate,
# one per supported major line:
#
#   debian:trixie-slim    Tesseract 5.5
#   debian:bookworm-slim  Tesseract 5.3
#   debian:bullseye-slim  Tesseract 4.1 (from archive.debian.org)
#
# Each image has the eng and deu packs and ImageMagick, which renders the
# test image inside the container. The local interpreter ($JENNIFER,
# default `jennifer`) is mounted into the container, so it must be
# statically linked.
#
# Optional: it runs only with TESSERACT_GATE=1 and a working Docker, and
# skips otherwise, so CI passes without it.
#
# Usage: TESSERACT_GATE=1 tools/check-extra.sh
set -euo pipefail
cd "$(dirname "$0")/.."

JENNIFER="${JENNIFER:-jennifer}"

if [[ "${TESSERACT_GATE:-}" != 1 ]]; then
    echo "tesseract gate: skipped (set TESSERACT_GATE=1 to run it against Tesseract containers)"
    exit 0
fi
if ! command -v docker >/dev/null 2>&1 || ! docker info >/dev/null 2>&1; then
    echo "tesseract gate: skipped (no working docker)"
    exit 0
fi
binary="$(command -v "$JENNIFER")"
echo "tesseract gate: $("$JENNIFER" version)"

for spec in trixie:5 bookworm:5 bullseye:4; do
    base="${spec%%:*}"
    major="${spec##*:}"
    docker build -q --build-arg BASE="debian:${base}-slim" -t "jennifer-deck-tesseract:${base}" \
        tools/gate >/dev/null
    echo "--- debian ${base}: $(docker run --rm "jennifer-deck-tesseract:${base}" tesseract --version \
        | head -1)"
    docker run --rm --network none -v "$PWD:/deck:ro" -v "$binary:/usr/local/bin/jennifer:ro" \
        "jennifer-deck-tesseract:${base}" jennifer run /deck/tools/tesseract-gate.j "$major"
done
echo "tesseract gate: passed"
