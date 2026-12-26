# SPDX-License-Identifier: LGPL-3.0-only
# SPDX-FileCopyrightText: Copyright (C) 2026 mplx <mplx@jennifer-lang.dev>
# pragma-jennifer-version: >=0.31.0
# pragma-jennifer-capability: exec

/**
 * OCR through the Tesseract command line: plain text, the words with their
 * boxes and confidences from the TSV output, hOCR and ALTO passed through,
 * and searchable PDF. Options cover the languages (`-l`), the page
 * segmentation mode (`--psm`), the engine mode (`--oem`), the resolution
 * (`--dpi`) and `-c` variables, each checked before anything runs.
 *
 * Every call runs `tesseract` once, on this machine, with a deadline and a
 * cap on everything it writes; at either, its process group gets SIGTERM,
 * then SIGKILL. The image is the caller's file, or bytes given to
 * Tesseract on its standard input; the outputs go to a private scratch
 * directory (mode 0700) that is removed after the call. Settings and
 * options are structs with declared defaults, the options the optional
 * last parameter of every OCR call. `detect` reads the version (4.1.0 up
 * to, not including, 6.0.0) and the installed language packs once; a call
 * asking for a pack that is
 * not installed is refused before it runs.
 *
 * | topic | covers |
 * | --- | --- |
 * | `core` | `Tesseract`, `version`, `languages`, `detect`, `TesseractError` |
 * | `options` | `Options`, `Image`, `imageFile`, `imageBytes` |
 * | `tsv` | `Row`, `parseTsv`, `words` |
 * | `ocr` | `Output`, `recognize`, `text`, `tsv`, `hocr`, `alto`, `pdf` |
 *
 * @module tesseract
 * @see https://tesseract-ocr.github.io/tessdoc/Command-Line-Usage.html
 * @example
 *   def t as tesseract.Tesseract init tesseract.detect();
 *   def o as tesseract.Options init tesseract.Options{languages: ["eng", "deu"]};
 *   io.printf("%s", tesseract.text($t, tesseract.imageFile("scan.png"), $o));
 */
use convert;
use encoding;
use fs;
use lists;
use maps;
use math;
use os;
use path;
use regex;
use strings;
use time;

include "topics/core.j";
include "topics/options.j";
include "topics/tsv.j";
include "topics/ocr.j";
