# @skiffyard/tesseract

[![test](https://github.com/skiffyard/deck-tesseract/actions/workflows/test.yml/badge.svg)](https://github.com/skiffyard/deck-tesseract/actions/workflows/test.yml)
[![Documentation](https://img.shields.io/badge/docs-github%20pages-blue)](https://skiffyard.github.io/deck-tesseract/)
[![release](https://img.shields.io/github/v/release/skiffyard/deck-tesseract)](https://github.com/skiffyard/deck-tesseract/releases/latest)

OCR for [Jennifer](https://jennifer-lang.dev/) programs through the
Tesseract command line: plain text, the words with their boxes and
confidences (TSV), hOCR, ALTO and searchable PDF, from an image file or
image bytes. Languages, page segmentation and engine modes, resolution and
`-c` variables are checked before the run; every run has a deadline and an
output cap, and its failures are one typed error.

**[Documentation](https://skiffyard.github.io/deck-tesseract/)**

## Install

```sh
jvc add @skiffyard/tesseract
```

This vendors the deck to `vendor/skiffyard/tesseract/`. Without `jvc`,
unpack the `src/` subtree of a release archive
(`skiffyard-tesseract-<version>.tar.gz`) there.

## Usage

```jennifer
import "@skiffyard/tesseract/" as tesseract;

def t as tesseract.Tesseract init tesseract.detect();
def out as tesseract.Output init tesseract.recognize(
    $t,
    tesseract.imageFile("scan.png"),
    ["text", "tsv", "pdf"],
    tesseract.Options{languages: ["eng", "deu"]});
io.printf("%s", $out.text);
for (def w in tesseract.words($out.rows)) {
    io.printf("%s %f|prec=1\n", $w.text, $w.confidence);
}
fs.writeBytes("scan.pdf", $out.pdf);
```

## Requirements

| Needs | Notes |
|---|---|
| Jennifer 0.31.0 or newer, default binary | capability `exec`; not `jennifer-tiny` |
| `tesseract` 4.1.0 up to, not including, 6.0.0 | tested with 4.1.1, 5.3.0 and 5.5.0 |
| a language pack per language | `tesseract-ocr-eng`, `tesseract-ocr-deu`, ... on Debian |

## Development

```sh
tools/check-all.sh                     # the full gate, as CI runs it
jennifer test src/tesseract_test.j     # the test overlay (a fake tesseract)
TESSERACT_GATE=1 tools/check-extra.sh  # against the real tesseract in Docker
tools/pack.sh dist                     # build the release archive
```

## Licence

LGPL-3.0-only, see [LICENSE](LICENSE). Copyright (C) 2026 mplx &lt;mplx@jennifer-lang.dev&gt;.

`tools/check-headers.sh` checks every source file's SPDX header against
`deck.toml`.
