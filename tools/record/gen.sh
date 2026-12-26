#!/bin/sh
# SPDX-License-Identifier: LGPL-3.0-only
# SPDX-FileCopyrightText: Copyright (C) 2026 mplx <mplx@jennifer-lang.dev>
#
# Turn the recordings of record.sh (one directory per gate image) into
# src/topics/fixtures/records_test.j: each file as base64 in 76-character
# chunks, so the constants hold the exact bytes tesseract wrote.
#
# Usage: tools/record/gen.sh <dir-5.5> <dir-5.3> <dir-4.1> > src/topics/fixtures/records_test.j
#        jennifer fmt -w src/topics/fixtures/records_test.j
set -eu
[ $# -eq 3 ] || { echo "usage: $0 <dir-5.5> <dir-5.3> <dir-4.1>" >&2; exit 2; }

# emit NAME FILE DESCRIPTION
emit() {
    printf '\n/** %s */\n' "$3"
    printf 'def const %s as list of string init [\n' "$1"
    base64 -w 76 "$2" | sed -e 's/^/    "/' -e 's/$/",/' | sed '$ s/,$//'
    if [ ! -s "$2" ]; then printf '    ""\n'; fi
    printf '];\n'
}

cat <<'HEAD'
# SPDX-License-Identifier: LGPL-3.0-only
# SPDX-FileCopyrightText: Copyright (C) 2026 mplx <mplx@jennifer-lang.dev>
# pragma-jennifer-version: >=0.31.0

# tesseract - output recorded from the real tesseract in the gate images
# (tools/gate: Debian trixie 5.5.0, bookworm 5.3.0, bullseye 4.1.1) by
# tools/record/record.sh, written out by tools/record/gen.sh. Each constant
# is a file's bytes in base64 chunks; `record(name)` decodes one. The OCR
# input was image.png, two lines rendered by ImageMagick:
# "The quick brown fox" and "Grüße aus Innsbruck", with -l eng+deu --psm 3.
HEAD
emit IMAGE_PNG "$1/image.png" "The test image (PNG, 900 x 170, 150 dpi)."
emit PDF_V55 "$1/ocr.pdf" "Searchable PDF from 5.5.0."
for v in V55:"$1":5.5.0 V53:"$2":5.3.0 V41:"$3":4.1.1; do
    tag="${v%%:*}"
    rest="${v#*:}"
    d="${rest%:*}"
    ver="${rest##*:}"
    emit "VERSION_$tag" "$d/version.stdout" "\`tesseract --version\`, standard output, $ver."
    emit "LANGS_$tag" "$d/langs.stdout" "\`tesseract --list-langs\`, standard output, $ver."
    emit "TEXT_$tag" "$d/ocr.txt" "The \`txt\` output, $ver."
    emit "TSV_$tag" "$d/ocr.tsv" "The \`tsv\` output, $ver."
    emit "HOCR_$tag" "$d/ocr.hocr" "The \`hocr\` output, $ver."
    emit "ALTO_$tag" "$d/ocr.xml" "The \`alto\` output, $ver."
    emit "OCR_ERR_$tag" "$d/ocr.stderr" "Error output of the OCR run, $ver."
    emit "MISSING_ERR_$tag" "$d/missing.stderr" "Error output of \`-l xyz\` (exit 1), $ver."
    emit "PARTIAL_ERR_$tag" "$d/partial.stderr" "Error output of \`-l eng+xyz\` (exit 0), $ver."
    emit "BADVAR_ERR_$tag" "$d/badvar.stderr" "Error output of \`-c nosuchvariable=1\` (exit 0), $ver."
    emit "NOTIMAGE_ERR_$tag" "$d/notimage.stderr" "Error output for a text file as the image (exit 1), $ver."
done
