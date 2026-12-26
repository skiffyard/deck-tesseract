#!/usr/bin/env -S jennifer run
# SPDX-License-Identifier: LGPL-3.0-only
# SPDX-FileCopyrightText: Copyright (C) 2026 mplx <mplx@jennifer-lang.dev>
# pragma-jennifer-version: >=0.31.0

/**
 * The text of an image, then each word with its confidence and box:
 * jennifer run examples/words.j scan.png [languages]
 *
 * Needs `tesseract` on PATH; languages as `eng+deu` (default `eng`).
 */
use io;
use os;
use strings;

import "../src/tesseract.j" as tesseract;

if (len(os.ARGS) < 2 or len(os.ARGS) > 3) {
    io.printf("usage: words.j <image> [languages]\n");
    exit 2;
}
def t as tesseract.Tesseract init tesseract.detect();
def o as tesseract.Options;
if (len(os.ARGS) == 3) {
    $o.languages = strings.split(os.ARGS[2], "+");
}
def out as tesseract.Output init tesseract.recognize(
    $t,
    tesseract.imageFile(os.ARGS[1]),
    ["text", "tsv"],
    $o);
io.printf("Tesseract %s\n\n%s\n", $t.version, $out.text);
for (def w in tesseract.words($out.rows)) {
    io.printf(
        "%s|pad=20|align=left %f|prec=1|pad=5  %d,%d %dx%d\n",
        $w.text,
        $w.confidence,
        $w.left,
        $w.top,
        $w.width,
        $w.height);
}
