#!/bin/sh
# SPDX-License-Identifier: LGPL-3.0-only
# SPDX-FileCopyrightText: Copyright (C) 2026 mplx <mplx@jennifer-lang.dev>
#
# Record what the real tesseract prints, for the fixtures in
# src/topics/fixtures/records_test.j: run inside a gate image (tools/gate)
# with a writable directory mounted at /out, then tools/record/gen.sh.
#
#   docker run --rm -v "$PWD/out:/out" -v "$PWD/tools/record:/record:ro" \
#       jennifer-deck-tesseract:trixie sh /record/record.sh
set -u
out=/out
cd "$(mktemp -d)"
convert -size 900x170 xc:white -font DejaVu-Sans -pointsize 40 -fill black \
    -annotate +30+70 'The quick brown fox' -annotate +30+140 'Grüße aus Innsbruck' \
    -units PixelsPerInch -density 150 -depth 8 -type Grayscale "$out/image.png"

# rec NAME ARGS... : stdout, stderr and the exit code of one call
rec() {
    name="$1"
    shift
    tesseract "$@" >"$out/$name.stdout" 2>"$out/$name.stderr"
    echo $? >"$out/$name.exit"
}
rec version --version
rec langs --list-langs
rec ocr "$out/image.png" "$out/ocr" -l eng+deu --psm 3 txt tsv hocr alto pdf
rec missing "$out/image.png" "$out/missing" -l xyz txt
rec partial "$out/image.png" "$out/partial" -l eng+xyz txt
rec badvar "$out/image.png" "$out/badvar" -c nosuchvariable=1 txt
rec badpsm "$out/image.png" "$out/badpsm" --psm 99 txt
printf 'not an image\n' >"$out/notimage.bin"
rec notimage "$out/notimage.bin" "$out/notimage" txt
ls -l "$out"
