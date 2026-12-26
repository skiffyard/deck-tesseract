#!/usr/bin/env -S jennifer run
# SPDX-License-Identifier: LGPL-3.0-only
# SPDX-FileCopyrightText: Copyright (C) 2026 mplx <mplx@jennifer-lang.dev>
# pragma-jennifer-version: >=0.31.0

/**
 * The deck against a real tesseract: run by tools/check-extra.sh inside a
 * gate image (tools/gate), with ImageMagick to render the test image.
 * Prints one line per check and exits 1 on the first failure.
 *
 * Usage: jennifer run tools/tesseract-gate.j <major>
 */
use convert;
use fs;
use io;
use lists;
use os;
use strings;

import "../src/tesseract.j" as tesseract;

/**
 * Stop with a failure.
 *
 * @param what {string} the check that failed
 */
func failed(what as string) {
    io.printf("FAIL %s\n", $what);
    exit 1;
}

/**
 * Report a check.
 *
 * @param ok {bool} whether it held
 * @param what {string} the check
 */
func check(ok as bool, what as string) {
    if (not $ok) {
        failed($what);
    }
    io.printf("ok   %s\n", $what);
}

/**
 * Run a call that must throw a tesseract error with a reason.
 *
 * @param e {tesseract.TesseractError} the caught error
 * @param reason {string} the reason expected
 * @param what {string} the check
 */
func refused(e as tesseract.TesseractError, reason as string, what as string) {
    check($e.kind == "tesseract" and $e.reason == $reason, $what + " (" + $e.message + ")");
}

if (len(os.ARGS) != 2) {
    io.printf("usage: tesseract-gate.j <major>\n");
    exit 2;
}
def work as string init fs.makeTempDir("", "tesseract-gate-");
defer fs.removeAll($work);
def png as string init $work + "/page.png";
def r as os.Result init os.run([
    "convert",
    "-size",
    "1200x260",
    "xc:white",
    "-font",
    "DejaVu-Sans",
    "-pointsize",
    "48",
    "-fill",
    "black",
    "-annotate",
    "+40+90",
    "The quick brown fox jumps",
    "-annotate",
    "+40+190",
    "Grüße aus Innsbruck",
    "-units",
    "PixelsPerInch",
    "-density",
    "200",
    $png
]);
if ($r.exitCode != 0) {
    failed("convert: " + $r.stderr);
}

def t as tesseract.Tesseract init tesseract.detect();
check(strings.startsWith($t.version, os.ARGS[1] + "."), "version " + $t.version);
for (def lang in ["eng", "deu", "osd"]) {
    check(lists.contains($t.languages, $lang), "language pack " + $lang);
}

def img as tesseract.Image init tesseract.imageFile($png);
def o as tesseract.Options init tesseract.Options{languages: ["eng", "deu"]};
def plain as string init tesseract.text($t, $img, $o);
check(strings.contains($plain, "quick brown fox"), "text: " + strings.replace($plain, "\n", " | "));
check(strings.contains($plain, "Grüße aus Innsbruck"), "text with eng+deu");

def rows as list of tesseract.Row init tesseract.tsv($t, $img, $o);
def found as list of string init [];
for (def w in tesseract.words($rows)) {
    $found[] = $w.text;
    if ($w.confidence < 0.0 or $w.confidence > 100.0 or $w.left + $w.width > 1200 or
        $w.top + $w.height > 260) {
        failed("tsv word " + $w.text + " out of range");
    }
}
check(
    lists.contains($found, "quick") and lists.contains($found, "Innsbruck"),
    "tsv: " + convert.toString(len($rows)) + " rows, words " + strings.join($found, " "));

check(strings.contains(tesseract.hocr($t, $img, $o), "ocrx_word"), "hocr");
check(strings.contains(tesseract.alto($t, $img, $o), "<alto"), "alto");
def doc as bytes init tesseract.pdf($t, $img, $o);
check(len($doc) > 1000, "pdf: " + convert.toString(len($doc)) + " bytes");

def all as tesseract.Output init tesseract.recognize(
    $t,
    tesseract.imageBytes(fs.readBytes($png)),
    tesseract.FORMATS,
    $o);
check(
    strings.contains($all.text, "brown") and len($all.rows) > 0 and $all.hocr != "" and
        $all.alto != "" and len($all.pdf) > 0,
    "recognize, every format, image bytes on stdin");
check(strings.contains($all.hocr, "image \"stdin\""), "hocr of image bytes names stdin");
check(
    tesseract.text($t, tesseract.imageBytes(fs.readBytes($png)), $o) == $plain,
    "image bytes read as the file is");

def tuned as tesseract.Options init $o;
$tuned.psm = 6;
$tuned.engine = "lstm";
$tuned.dpi = 200;
$tuned.variables = {"preserve_interword_spaces": "1"};
check(strings.contains(tesseract.text($t, $img, $tuned), "fox"), "psm 6, oem 1, dpi 200, -c");

for (def dir in ["/usr/share/tesseract-ocr/5/tessdata", "/usr/share/tesseract-ocr/4.00/tessdata"]) {
    if (fs.isDir($dir)) {
        def withDir as tesseract.Tesseract init $t;
        $withDir.tessdata = $dir;
        check(lists.contains(tesseract.languages($withDir), "deu"), "--tessdata-dir " + $dir);
        check(
            strings.contains(tesseract.text($withDir, $img, $o), "fox"),
            "ocr with --tessdata-dir");
    }
}

def missing as tesseract.Options init tesseract.Options{languages: ["fra"]};
try {
    tesseract.text($t, $img, $missing);
    failed("fra was not refused");
} catch (e) {
    refused($e, "language", "fra refused before the run");
}
def claims as tesseract.Tesseract init $t;
$claims.languages[] = "fra";
try {
    tesseract.text($claims, $img, $missing);
    failed("fra ran");
} catch (e) {
    refused($e, "language", "fra refused by tesseract");
}
$missing.languages = ["eng", "fra"];
try {
    tesseract.text($claims, $img, $missing);
    failed("eng+fra ran");
} catch (e) {
    refused($e, "language", "eng+fra refused by tesseract");
}

def badvar as tesseract.Options init tesseract.Options{variables: {"nosuchvariable": "1"}};
try {
    tesseract.text($t, $img, $badvar);
    failed("nosuchvariable ran");
} catch (e) {
    refused($e, "option", "an unknown variable");
}

fs.writeString($work + "/list.txt", $png + "\n");
try {
    tesseract.text($t, tesseract.imageFile($work + "/list.txt"), $o);
    failed("an image list ran");
} catch (e) {
    refused($e, "input", "an image list refused");
}

def quick as tesseract.Tesseract init $t;
$quick.timeoutMs = 1;
try {
    tesseract.text($quick, $img, $o);
    failed("no deadline");
} catch (e) {
    check($e.kind == "timeout", "deadline: " + $e.message);
}
def small as tesseract.Tesseract init $t;
$small.maxOutput = 100;
try {
    tesseract.pdf($small, $img, $o);
    failed("no cap");
} catch (e) {
    check($e.kind == "limit", "cap: " + $e.message);
}
def plainDefaults as string init tesseract.text($t, $img);
check(strings.contains($plainDefaults, "fox"), "text with the options left out");
io.printf("tesseract gate: Tesseract %s passed\n", $t.version);
