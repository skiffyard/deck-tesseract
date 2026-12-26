<!-- SPDX-License-Identifier: LGPL-3.0-only -->
<!-- SPDX-FileCopyrightText: Copyright (C) 2026 mplx <mplx@jennifer-lang.dev> -->

# @skiffyard/tesseract

OCR for a Jennifer program through the Tesseract command line: plain text,
the words with their boxes and confidences, hOCR, ALTO and searchable PDF,
from an image file or image bytes. Every option is checked before the run;
every run has a deadline and an output cap.

| Guide | Covers |
|---|---|
| [The program](program.md) | `Tesseract`, `detect`, `version`, `languages`, the supported versions, deadline and cap |
| [Recognition](recognition.md) | images, `Options`, `recognize`, `text`, `hocr`, `alto`, `pdf` |
| [Words and boxes](words.md) | `tsv`, `Row`, `parseTsv`, `words` |
| [Errors](errors.md) | `TesseractError` and its reasons, `"timeout"`, `"limit"` |
| [Cheatsheet](cheatsheet.md) | every export |
| [Design](design.md) | decisions, limits, testing |

## Conventions

Snippets assume these imports:

```jennifer
use io;
use fs;

import "@skiffyard/tesseract/" as tesseract;
```

The trailing slash resolves to the entry module.

```jennifer
def t as tesseract.Tesseract init tesseract.detect();
def out as tesseract.Output init tesseract.recognize(
    $t,
    tesseract.imageFile("scan.png"),
    ["text", "tsv", "pdf"],
    tesseract.Options{languages: ["eng", "deu"]});
io.printf("%s", $out.text);
fs.writeBytes("scan.pdf", $out.pdf);
```

## Requirements

| Needs | Notes |
|---|---|
| Jennifer 0.31.0 or newer, default binary | capability `exec`; `jennifer-tiny` has none |
| `tesseract` 4.1.0 up to, not including, 6.0.0 | on `PATH`, or a path in `program` |
| a language pack per language | `tesseract-ocr-eng`, `tesseract-ocr-deu`, ... on Debian |

Tested against Tesseract 4.1.1, 5.3.0 and 5.5.0 (Debian bullseye, bookworm
and trixie). Scanned PDFs need their pages rendered to images first.
