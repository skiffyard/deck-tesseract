#!/usr/bin/env -S jennifer run
# SPDX-License-Identifier: LGPL-3.0-only
# SPDX-FileCopyrightText: Copyright (C) 2026 mplx <mplx@jennifer-lang.dev>
# pragma-jennifer-version: >=0.31.0

/**
 * A searchable PDF from a scanned page: the image with an invisible text
 * layer. jennifer run examples/searchable.j scan.png scan.pdf
 *
 * Needs `tesseract` on PATH with the `eng` pack. A timeout or the output
 * cap is reported apart from Tesseract's own errors.
 */
use fs;
use io;
use os;

import "../src/tesseract.j" as tesseract;

if (len(os.ARGS) != 3) {
    io.printf("usage: searchable.j <image> <out.pdf>\n");
    exit 2;
}
def t as tesseract.Tesseract init tesseract.detect();
$t.timeoutMs = 120000;
try {
    def doc as bytes init tesseract.pdf($t, tesseract.imageFile(os.ARGS[1]));
    fs.writeBytes(os.ARGS[2], $doc);
    io.printf("wrote %s, %d bytes\n", os.ARGS[2], len($doc));
} catch (e) {
    if ($e.kind == "tesseract") {
        def err as tesseract.TesseractError init $e;
        io.printf("%s (reason %s)\n%s", $err.message, $err.reason, $err.stderr);
        exit 1;
    }
    io.printf("%s: %s\n", $e.kind, $e.message);
    exit 1;
}
