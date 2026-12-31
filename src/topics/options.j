# SPDX-License-Identifier: LGPL-3.0-only
# SPDX-FileCopyrightText: Copyright (C) 2026 mplx <mplx@jennifer-lang.dev>
# pragma-jennifer-version: >=0.31.0

# tesseract - options: what to recognise (languages, modes, resolution,
# variables), the image, and the checks and argument words for both.
# Spliced into tesseract.j via include.

/** The lowest resolution `dpi` takes: Tesseract replaces anything below it. */
export def const MIN_DPI as int init 70;

/** The highest resolution `dpi` takes: Tesseract replaces anything above it. */
export def const MAX_DPI as int init 2400;

# a `-c` variable name: Tesseract's parameters are C identifiers
def const VARIABLE as string init '^[A-Za-z_][A-Za-z0-9_]*$';

# the longest `-c` name and value the deck passes on
def const MAX_VARIABLE_NAME as int init 128;
def const MAX_VARIABLE_VALUE as int init 4096;

# variables the deck sets itself or that write files of their own
def const MANAGED_VARIABLES as list of string init [
    "debug_file",
    "tessedit_dump_pageseg_images",
    "tessedit_ocr_engine_mode",
    "tessedit_pageseg_mode",
    "tessedit_write_images",
    "tessedit_write_params_to_file"
];

# variables that name a file Tesseract reads
def const FILE_VARIABLES as list of string init ["user_patterns_file", "user_words_file"];

# the prefix of the variables that turn output renderers on and off
def const RENDERER_PREFIX as string init "tessedit_create_";

# `engine` names and their `--oem` numbers
def const ENGINES as map of string to string init {
    "legacy": "0",
    "lstm": "1",
    "combined": "2",
    "default": "3"
};

/**
 * What to recognise and how. `Options{}` is Tesseract's defaults: English,
 * automatic page segmentation, the default engine, the resolution from the
 * image, no variables; a literal names only what it changes. Every call
 * checks the fields again.
 *
 * @field languages {list of string} the language packs, joined with `+` for `-l`; empty for
 *   Tesseract's default, `eng`
 * @field psm {int} the page segmentation mode for `--psm`, 1 to 13; 0 for Tesseract's default
 *   (3, fully automatic). Mode 0, orientation and script detection alone, is not offered
 * @field engine {string} the engine mode for `--oem`: `"legacy"` (0), `"lstm"` (1),
 *   `"combined"` (2), `"default"` (3), or `""` to leave it out
 * @field dpi {int} the image resolution for `--dpi`, `MIN_DPI` to `MAX_DPI`; 0 for the one the
 *   image records
 * @field variables {map of string to string} `-c name=value` settings, passed in name order; a
 *   relative path in `user_words_file` or `user_patterns_file` is taken from the current directory
 * @example
 *   def o as tesseract.Options init tesseract.Options{languages: ["eng", "deu"], psm: 6};
 */
export def struct Options {
    languages as list of string init [],
    psm as int init 0,
    engine as string init "",
    dpi as int init 0,
    variables as map of string to string init {}
};

/**
 * Refuse options Tesseract would read differently or not at all.
 *
 * @param o {Options} the options
 * @throws {TesseractError} kind "tesseract" (reason "input") for a refused field
 */
func checkOptions(o as Options) {
    def seen as map of string to bool init {};
    for (def name in $o.languages) {
        checkLanguage($name);
        if (maps.has($seen, $name)) {
            fail("input", "the language " + shown($name) + " is listed twice");
        }
        $seen[$name] = true;
    }
    if ($o.psm < 0 or $o.psm > 13) {
        fail(
            "input",
            "the page segmentation mode is 1 to 13, or 0 for the default, got " +
                convert.toString($o.psm));
    }
    if ($o.engine != "" and not maps.has(ENGINES, $o.engine)) {
        fail(
            "input",
            "the engine is \"legacy\", \"lstm\", \"combined\", \"default\" or \"\", got " +
                shown($o.engine));
    }
    if ($o.dpi != 0 and ($o.dpi < MIN_DPI or $o.dpi > MAX_DPI)) {
        fail(
            "input",
            "the resolution is " + convert.toString(MIN_DPI) + " to " +
                convert.toString(MAX_DPI) + " dpi, or 0 for the image's own, got " +
                convert.toString($o.dpi));
    }
    for (def name in maps.keys($o.variables)) {
        checkVariable($name, $o.variables[$name]);
    }
}

/**
 * Refuse a `-c` variable that is not one argument word Tesseract reads
 * back unchanged, or that the deck manages itself.
 *
 * @param name {string} the variable
 * @param value {string} its value
 * @throws {TesseractError} kind "tesseract" (reason "input") if it is refused
 */
func checkVariable(name as string, value as string) {
    if (len($name) > MAX_VARIABLE_NAME or not regex.matches(VARIABLE, $name)) {
        fail(
            "input",
            "a variable name is letters, digits and _ (at most " +
                convert.toString(MAX_VARIABLE_NAME) + "), got " + shown($name));
    }
    if (lists.contains(MANAGED_VARIABLES, $name) or strings.startsWith($name, RENDERER_PREFIX)) {
        fail(
            "input",
            "the variable " + $name + " is set by the deck or writes files of its own; " +
                "use the options and the formats instead");
    }
    if (len($value) > MAX_VARIABLE_VALUE) {
        fail(
            "input",
            "the value of " + $name + " is longer than " +
                convert.toString(MAX_VARIABLE_VALUE) + " characters");
    }
    if (regex.matches(CONTROL, $value)) {
        fail("input", "the value of " + $name + " holds a control character: " + shown($value));
    }
}

/**
 * The language packs a run loads: the options' own, or `eng`.
 *
 * @param o {Options} the options
 * @return {list of string} the packs
 */
func wanted(o as Options) {
    if (len($o.languages) == 0) {
        return ["eng"];
    }
    return $o.languages;
}

/**
 * Refuse a run that asks for a language pack that is not installed.
 *
 * @param t {Tesseract} the settings, with `languages`
 * @param o {Options} the options
 * @throws {TesseractError} kind "tesseract" (reason "language") for a missing pack
 */
func checkInstalled(t as Tesseract, o as Options) {
    for (def name in wanted($o)) {
        if (not lists.contains($t.languages, $name)) {
            fail(
                "language",
                "the language pack " + shown($name) + " is not installed (" +
                    cleaned(strings.join($t.languages, ", "), 200) + " are)");
        }
    }
}

/**
 * The argument words for the options, in Tesseract's spelling.
 *
 * @param o {Options} the options, checked
 * @return {list of string} `-l`, `--psm`, `--oem`, `--dpi` and `-c` words, each only when set
 */
func optionArgs(o as Options) {
    def out as list of string init [];
    if (len($o.languages) > 0) {
        $out = lists.concat($out, ["-l", strings.join($o.languages, "+")]);
    }
    if ($o.psm != 0) {
        $out = lists.concat($out, ["--psm", convert.toString($o.psm)]);
    }
    if ($o.engine != "") {
        $out = lists.concat($out, ["--oem", ENGINES[$o.engine]]);
    }
    if ($o.dpi != 0) {
        $out = lists.concat($out, ["--dpi", convert.toString($o.dpi)]);
    }
    for (def name in lists.sort(maps.keys($o.variables))) {
        def value as string init $o.variables[$name];
        if ($value != "" and lists.contains(FILE_VARIABLES, $name)) {
            $value = absolute($value);
        }
        $out = lists.concat($out, ["-c", $name + "=" + $value]);
    }
    return $out;
}

# --- the image --------------------------------------------------------------

/**
 * An image to recognise: a file, or bytes. Build it with `imageFile` or
 * `imageBytes` (a literal would have to name the bytes field, which has no
 * default); exactly one of the fields is set.
 *
 * @field path {string} the image file, `""` for bytes
 * @field data {bytes} the image bytes, empty for a file
 */
export def struct Image {
    path as string,
    data as bytes
};

/**
 * An image file, read by Tesseract where it is. A relative path is taken
 * from the current directory.
 *
 * @param p {string} the file
 * @return {Image} the image
 * @example
 *   def img as tesseract.Image init tesseract.imageFile("scans/page1.png");
 */
export func imageFile(p as string) as Image {
    def none as bytes;
    return Image{path: $p, data: $none};
}

/**
 * Image bytes, handed to Tesseract on its standard input.
 *
 * @param data {bytes} the image, as a PNG, JPEG, TIFF, BMP, GIF, PNM, WebP or JPEG 2000 file
 *   holds it
 * @return {Image} the image
 * @example
 *   def img as tesseract.Image init tesseract.imageBytes(fs.readBytes("page1.png"));
 */
export func imageBytes(data as bytes) as Image {
    return Image{path: "", data: $data};
}

/**
 * The image format the first bytes of a file announce, as Leptonica tells
 * them apart.
 *
 * @param head {bytes} the first bytes, up to 16
 * @return {string} `"png"`, `"jpeg"`, `"tiff"`, `"bmp"`, `"gif"`, `"pnm"`, `"webp"`, `"jp2"`,
 *   `"pdf"` (refused, but named in the message), or `""` for none of them
 */
func formatOf(head as bytes) {
    def hex as string init encoding.toText("hex", $head);
    if (strings.startsWith($hex, "89504e470d0a1a0a")) {
        return "png";
    }
    if (strings.startsWith($hex, "ffd8ff")) {
        return "jpeg";
    }
    if (strings.startsWith($hex, "49492a00") or strings.startsWith($hex, "4d4d002a")) {
        return "tiff";
    }
    if (strings.startsWith($hex, "424d")) {
        return "bmp";
    }
    if (strings.startsWith($hex, "474946383761") or strings.startsWith($hex, "474946383961")) {
        return "gif";
    }
    if (regex.matches('^50(3[1-7])(09|0a|0d|20)', $hex)) {
        return "pnm";
    }
    if (regex.matches('^52494646[0-9a-f]{8}57454250', $hex)) {
        return "webp";
    }
    if (strings.startsWith($hex, "0000000c6a5020200d0a870a") or
        strings.startsWith($hex, "ff4fff51")) {
        return "jp2";
    }
    if (strings.startsWith($hex, "25504446")) {
        return "pdf";
    }
    return "";
}

/**
 * Refuse bytes that do not start like an image Tesseract reads. Tesseract
 * reads any other file as a list of image file names, one per line, so a
 * text file would make it open the files it names.
 *
 * @param head {bytes} the first bytes
 * @param what {string} the image, for the message
 * @throws {TesseractError} kind "tesseract" (reason "input") if they do not
 */
func checkFormat(head as bytes, what as string) {
    def format as string init formatOf($head);
    if ($format == "pdf") {
        fail("input", $what + " is a PDF; Tesseract reads images, so render its pages first");
    }
    if ($format == "") {
        fail("input", $what + " is not a PNG, JPEG, TIFF, BMP, GIF, PNM, WebP or JPEG 2000 image");
    }
}

/**
 * Refuse an image that is not exactly one of a file and bytes, a file
 * that is missing, or content that is not an image.
 *
 * @param img {Image} the image
 * @throws {TesseractError} kind "tesseract" (reason "input") if it is refused
 */
func checkImage(img as Image) {
    if (($img.path == "") == (len($img.data) == 0)) {
        fail("input", "an image is a file or bytes, exactly one of them");
    }
    if ($img.path == "") {
        def most as int init 16;
        if (len($img.data) < $most) {
            $most = len($img.data);
        }
        checkFormat($img.data[..$most], "the image");
        return;
    }
    if (regex.matches(CONTROL, $img.path)) {
        fail("input", "the image path holds a control character: " + shown($img.path));
    }
    if (not fs.isFile($img.path)) {
        fail("input", "the image " + shown($img.path) + " is not a file");
    }
    def head as bytes;
    try {
        def f as fs.File init fs.open($img.path, "read");
        defer fs.close($f);
        $head = fs.readBytes($f, 16);
    } catch (e) {
        if ($e.kind == "cancelled") {
            throw $e;
        }
        fail(
            "input",
            "cannot read the image " + shown($img.path) + ": " + cleaned($e.message, 200));
    }
    checkFormat($head, "the image " + shown($img.path));
}

/**
 * The image word for the run: `stdin` for bytes, which go to Tesseract's
 * standard input, or the caller's file as an absolute path (so Tesseract
 * never reads a file named `stdin` or `-` as its own words).
 *
 * @param img {Image} the image, checked
 * @return {string} the word
 */
func imageArg(img as Image) {
    if ($img.path == "") {
        return "stdin";
    }
    return absolute($img.path);
}
