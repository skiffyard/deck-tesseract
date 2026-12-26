# SPDX-License-Identifier: LGPL-3.0-only
# SPDX-FileCopyrightText: Copyright (C) 2026 mplx <mplx@jennifer-lang.dev>
# pragma-jennifer-version: >=0.31.0

# tesseract - ocr: one run for any set of output formats, and a call per
# format. Spliced into tesseract.j via include.

/** The output formats `recognize` takes, in the order Tesseract renders them. */
export def const FORMATS as list of string init ["text", "tsv", "hocr", "alto", "pdf"];

# each format's config name (the word on the command line) and file extension
def const CONFIG_OF as map of string to string init {
    "text": "txt",
    "tsv": "tsv",
    "hocr": "hocr",
    "alto": "alto",
    "pdf": "pdf"
};
def const EXTENSION_OF as map of string to string init {
    "text": "txt",
    "tsv": "tsv",
    "hocr": "hocr",
    "alto": "xml",
    "pdf": "pdf"
};

/**
 * What one run produced, one field per format; a format not asked for
 * stays empty.
 *
 * @field text {string} the plain text (`"text"`); 4.x ends each page with a form feed
 * @field rows {list of Row} the TSV rows (`"tsv"`)
 * @field hocr {string} the hOCR document (`"hocr"`), unchanged
 * @field alto {string} the ALTO XML document (`"alto"`), unchanged
 * @field pdf {bytes} the searchable PDF (`"pdf"`): the image with an invisible text layer
 */
export def struct Output {
    text as string,
    rows as list of Row,
    hocr as string,
    alto as string,
    pdf as bytes
};

/**
 * Refuse a list of formats that is empty, names one twice, or names one
 * that is not in `FORMATS`.
 *
 * @param formats {list of string} the formats
 * @throws {TesseractError} kind "tesseract" (reason "input") if it is refused
 */
func checkFormats(formats as list of string) {
    if (len($formats) == 0) {
        fail("input", "no output format asked for");
    }
    def seen as map of string to bool init {};
    for (def f in $formats) {
        if (not lists.contains(FORMATS, $f)) {
            fail(
                "input",
                "a format is one of " + strings.join(FORMATS, ", ") + ", got " +
                    shown($f));
        }
        if (maps.has($seen, $f)) {
            fail("input", "the format " + $f + " is listed twice");
        }
        $seen[$f] = true;
    }
}

/**
 * Throw when a run that exited 0 says on its error output that a language
 * pack did not load or a variable was not set: Tesseract carries on
 * without them.
 *
 * @param err {string} the error output
 * @throws {TesseractError} kind "tesseract" (reason "language" or "option") if it says so
 */
func checkWarnings(err as string) {
    for (def line in strings.split($err, "\n")) {
        if (strings.startsWith($line, "Failed loading language ")) {
            failWith("language", cleaned(strings.trim($line), 300), 0, $err);
        }
        if (strings.startsWith($line, "Could not set option: ")) {
            failWith("option", cleaned(strings.trim($line), 300), 0, $err);
        }
    }
}

/**
 * The file a format was rendered to.
 *
 * @param base {string} the output base
 * @param format {string} the format
 * @return {bytes} its content
 * @throws {TesseractError} kind "tesseract" (reason "data") if Tesseract wrote none
 */
func rendered(base as string, format as string) {
    def file as string init $base + "." + EXTENSION_OF[$format];
    if (not fs.isFile($file)) {
        malformed("no " + $format + " output was written");
    }
    return fs.readBytes($file);
}

/**
 * Recognise the text in an image and render it in one or more formats,
 * in one run of Tesseract. The settings get `detect` first when they lack
 * the version or the languages; a language pack that is not installed is
 * refused before the run.
 *
 * @param t {Tesseract} the settings
 * @param img {Image} the image
 * @param formats {list of string} the formats, from `FORMATS`
 * @param o? {Options} the options; left out, `Options{}`
 * @return {Output} the outputs asked for
 * @throws {TesseractError} kind "tesseract": "input" for refused settings, image, options or
 *   formats; "start" if the program is missing; "language" for a pack that is not installed or
 *   did not load; "option" for a variable Tesseract did not set; "exit" for a non-zero exit, with
 *   the error output; "data" for output that is not what Tesseract writes; "version" outside the
 *   supported range
 * @throws {Error} kind "timeout" at the deadline, kind "limit" past the output cap
 * @example
 *   def out as tesseract.Output init tesseract.recognize(
 *       $t, tesseract.imageFile("scan.png"), ["text", "pdf"], tesseract.Options{psm: 6});
 *   fs.writeBytes("scan.pdf", $out.pdf);
 */
export func recognize(
    t as Tesseract,
    img as Image,
    formats as list of string,
    o? as Options) as Output {
    checkTesseract($t);
    checkImage($img);
    checkOptions($o);
    checkFormats($formats);
    def ready as Tesseract init resolved($t);
    checkInstalled($ready, $o);
    def dir as string init scratch();
    defer fs.removeAll($dir);
    def base as string init $dir + "/out/page";
    def args as list of string init lists.concat(baseArgs($ready), [imageArg($img), $base]);
    $args = lists.concat($args, optionArgs($o));
    for (def f in FORMATS) {
        if (lists.contains($formats, $f)) {
            $args[] = CONFIG_OF[$f];
        }
    }
    def r as os.BytesResult init execute($ready, $dir, $args, $img.data);
    if ($r.exitCode != 0) {
        exited($r);
    }
    checkWarnings(errorText($r.stderr));
    def none as bytes;
    def out as Output init Output{text: "", rows: [], hocr: "", alto: "", pdf: $none};
    if (lists.contains($formats, "text")) {
        $out.text = utf8(rendered($base, "text"), "text output");
    }
    if (lists.contains($formats, "tsv")) {
        $out.rows = parseTsv(utf8(rendered($base, "tsv"), "TSV output"));
    }
    if (lists.contains($formats, "hocr")) {
        $out.hocr = utf8(rendered($base, "hocr"), "hOCR output");
    }
    if (lists.contains($formats, "alto")) {
        $out.alto = utf8(rendered($base, "alto"), "ALTO output");
    }
    if (lists.contains($formats, "pdf")) {
        $out.pdf = rendered($base, "pdf");
        if (formatOf($out.pdf[..math.min(len($out.pdf), 16)]) != "pdf") {
            malformed("the pdf output does not start with %PDF");
        }
    }
    return $out;
}

/**
 * The plain text in an image.
 *
 * @param t {Tesseract} the settings
 * @param img {Image} the image
 * @param o? {Options} the options; left out, `Options{}`
 * @return {string} the text, lines ending in newlines; 4.x ends each page with a form feed
 * @throws {TesseractError} kind "tesseract", as `recognize`
 * @throws {Error} kind "timeout" and "limit", as `recognize`
 * @example
 *   io.printf("%s", tesseract.text($t, tesseract.imageFile("scan.png")));
 */
export func text(t as Tesseract, img as Image, o? as Options) as string {
    return recognize($t, $img, ["text"], $o).text;
}

/**
 * The TSV rows of an image: every page, block, paragraph, line and word
 * with its box, the words with their confidences. `words` keeps the
 * words.
 *
 * @param t {Tesseract} the settings
 * @param img {Image} the image
 * @param o? {Options} the options; left out, `Options{}`
 * @return {list of Row} the rows, in order
 * @throws {TesseractError} kind "tesseract", as `recognize`
 * @throws {Error} kind "timeout" and "limit", as `recognize`
 * @example
 *   def rows as list of tesseract.Row init tesseract.tsv($t, $img);
 */
export func tsv(t as Tesseract, img as Image, o? as Options) as list of Row {
    return recognize($t, $img, ["tsv"], $o).rows;
}

/**
 * The hOCR document of an image, as Tesseract writes it. For an image
 * given as bytes it names `stdin`.
 *
 * @param t {Tesseract} the settings
 * @param img {Image} the image
 * @param o? {Options} the options; left out, `Options{}`
 * @return {string} the XHTML document
 * @throws {TesseractError} kind "tesseract", as `recognize`
 * @throws {Error} kind "timeout" and "limit", as `recognize`
 * @example
 *   fs.writeString("scan.hocr", tesseract.hocr($t, $img));
 */
export func hocr(t as Tesseract, img as Image, o? as Options) as string {
    return recognize($t, $img, ["hocr"], $o).hocr;
}

/**
 * The ALTO XML document of an image, as Tesseract writes it. For an image
 * given as bytes it names `stdin`.
 *
 * @param t {Tesseract} the settings
 * @param img {Image} the image
 * @param o? {Options} the options; left out, `Options{}`
 * @return {string} the XML document
 * @throws {TesseractError} kind "tesseract", as `recognize`
 * @throws {Error} kind "timeout" and "limit", as `recognize`
 * @example
 *   fs.writeString("scan.xml", tesseract.alto($t, $img));
 */
export func alto(t as Tesseract, img as Image, o? as Options) as string {
    return recognize($t, $img, ["alto"], $o).alto;
}

/**
 * A searchable PDF of an image: the image with the recognised text as an
 * invisible layer.
 *
 * @param t {Tesseract} the settings
 * @param img {Image} the image
 * @param o? {Options} the options; left out, `Options{}`
 * @return {bytes} the PDF file
 * @throws {TesseractError} kind "tesseract", as `recognize`
 * @throws {Error} kind "timeout" and "limit", as `recognize`
 * @example
 *   fs.writeBytes("scan.pdf", tesseract.pdf($t, $img));
 */
export func pdf(t as Tesseract, img as Image, o? as Options) as bytes {
    return recognize($t, $img, ["pdf"], $o).pdf;
}
