# SPDX-License-Identifier: LGPL-3.0-only
# SPDX-FileCopyrightText: Copyright (C) 2026 mplx <mplx@jennifer-lang.dev>
# pragma-jennifer-version: >=0.31.0

# tesseract - tsv: Tesseract's TSV output as typed rows, read strictly.
# Spliced into tesseract.j via include.

/** The `level` of a page row. */
export def const LEVEL_PAGE as int init 1;

/** The `level` of a block row. */
export def const LEVEL_BLOCK as int init 2;

/** The `level` of a paragraph row. */
export def const LEVEL_PARAGRAPH as int init 3;

/** The `level` of a line row. */
export def const LEVEL_LINE as int init 4;

/** The `level` of a word row. */
export def const LEVEL_WORD as int init 5;

# the head line of Tesseract's TSV, 4.x and 5.x alike
def const TSV_HEAD as string init
    "level\tpage_num\tblock_num\tpar_num\tline_num\tword_num\tleft\ttop\twidth\theight\tconf\ttext";

# a count or coordinate; a confidence (an integer in 4.x, six decimals in 5.x)
def const NATURAL as string init '^(0|[1-9][0-9]{0,8})$';
def const CONFIDENCE as string init '^(-1|(0|[1-9][0-9]?)(\.[0-9]{1,6})?|100(\.0{1,6})?)$';

/**
 * One row of the TSV output: a page, block, paragraph, line or word with
 * its place in the page and its box in pixels.
 *
 * @field level {int} `LEVEL_PAGE` (1) to `LEVEL_WORD` (5)
 * @field page {int} the page number, from 1
 * @field block {int} the block number in the page, from 1; 0 on a page row
 * @field paragraph {int} the paragraph number in the block; 0 above paragraph rows
 * @field line {int} the line number in the paragraph; 0 above line rows
 * @field word {int} the word number in the line; 0 above word rows
 * @field left {int} the box's left edge
 * @field top {int} the box's top edge
 * @field width {int} the box's width
 * @field height {int} the box's height
 * @field confidence {float} the word's confidence, 0 to 100; -1 on the other levels
 * @field text {string} the word, `""` on the other levels
 */
export def struct Row {
    level as int,
    page as int,
    block as int,
    paragraph as int,
    line as int,
    word as int,
    left as int,
    top as int,
    width as int,
    height as int,
    confidence as float,
    text as string
};

/**
 * A count or coordinate field.
 *
 * @param s {string} the field
 * @param n {int} the line number, for the message
 * @param what {string} the column, for the message
 * @return {int} the value
 * @throws {TesseractError} kind "tesseract" (reason "data") if it is not a natural number
 */
func natural(s as string, n as int, what as string) {
    if (not regex.matches(NATURAL, $s)) {
        malformed("TSV line " + convert.toString($n) + ": " + $what + " is " + shown($s));
    }
    return convert.toInt($s);
}

# the number columns, page to word
def const PLACE_COLUMNS as list of string init
    [
    "page_num",
    "block_num",
    "par_num",
    "line_num",
    "word_num"
];

/**
 * Refuse a row whose numbers do not fit its level: the page number is
 * always from 1, each number down to the row's own level from 1, the ones
 * below it 0 (a line row has a block, paragraph and line number and word
 * number 0).
 *
 * @param r {Row} the row, its level checked
 * @param n {int} its line number, for messages
 * @throws {TesseractError} kind "tesseract" (reason "data") if they do not
 */
func checkPlace(r as Row, n as int) {
    def place as list of int init [$r.page, $r.block, $r.paragraph, $r.line, $r.word];
    for (def k in 0..len($place)) {
        if (($k < $r.level) != ($place[$k] != 0)) {
            def want as string init "0";
            if ($k < $r.level) {
                $want = "from 1";
            }
            malformed("TSV line " + convert.toString($n) + ": a level " +
                convert.toString($r.level) + " row has " + PLACE_COLUMNS[$k] + " " +
                convert.toString($place[$k]) + ", not " + $want);
        }
    }
}

/**
 * Read Tesseract's TSV output (`tsv` format): the head line, then one row
 * per page, block, paragraph, line and word, each line ending in a newline.
 * Every row has the 12 columns; numbers are natural numbers, the
 * confidence -1 or 0 to 100, and only word rows carry text and a
 * confidence other than -1. The page number is from 1, and each of block,
 * paragraph, line and word number is from 1 on rows of its level and
 * below, 0 above.
 *
 * @param s {string} the TSV text
 * @return {list of Row} the rows, in order
 * @throws {TesseractError} kind "tesseract" (reason "data") for a missing head line, a line
 *   without its newline, a row with another number of columns, a field out of its form, or
 *   numbers that do not fit the row's level
 * @example
 *   def rows as list of tesseract.Row init tesseract.parseTsv(fs.readString("page.tsv"));
 */
export func parseTsv(s as string) as list of Row {
    if (not strings.endsWith($s, "\n")) {
        malformed("the TSV does not end with a newline");
    }
    def lines as list of string init strings.split($s[..len($s) - 1], "\n");
    if ($lines[0] != TSV_HEAD) {
        malformed("the TSV starts with " + shown($lines[0]) + ", not its head line");
    }
    def rows as list of Row init [];
    for (def i in 1..len($lines)) {
        $rows[] = rowOf($lines[$i], $i + 1);
    }
    return $rows;
}

/**
 * One TSV row.
 *
 * @param line {string} the line, without its newline
 * @param n {int} its line number, for messages
 * @return {Row} the row
 * @throws {TesseractError} kind "tesseract" (reason "data") if it is not one
 */
func rowOf(line as string, n as int) {
    def f as list of string init strings.split($line, "\t");
    if (len($f) != 12) {
        malformed("TSV line " + convert.toString($n) + " has " + convert.toString(len($f)) +
            " columns, not 12");
    }
    def r as Row init Row{
        level: natural($f[0], $n, "level"),
        page: natural($f[1], $n, "page_num"),
        block: natural($f[2], $n, "block_num"),
        paragraph: natural($f[3], $n, "par_num"),
        line: natural($f[4], $n, "line_num"),
        word: natural($f[5], $n, "word_num"),
        left: natural($f[6], $n, "left"),
        top: natural($f[7], $n, "top"),
        width: natural($f[8], $n, "width"),
        height: natural($f[9], $n, "height"),
        confidence: 0.0,
        text: $f[11]
    };
    if ($r.level < LEVEL_PAGE or $r.level > LEVEL_WORD) {
        malformed("TSV line " + convert.toString($n) + ": level " + convert.toString($r.level));
    }
    checkPlace($r, $n);
    if (not regex.matches(CONFIDENCE, $f[10])) {
        malformed("TSV line " + convert.toString($n) + ": conf is " + shown($f[10]));
    }
    $r.confidence = convert.toFloat($f[10]);
    if ($r.level != LEVEL_WORD and ($r.text != "" or $f[10] != "-1")) {
        malformed("TSV line " + convert.toString($n) + ": a level " +
            convert.toString($r.level) + " row carries text or a confidence");
    }
    if (regex.matches(CONTROL, $r.text)) {
        malformed("TSV line " + convert.toString($n) + ": the text holds a control character");
    }
    return $r;
}

/**
 * The word rows that hold text, in reading order.
 *
 * @param rows {list of Row} rows from `parseTsv` or `tsv`
 * @return {list of Row} the rows of level `LEVEL_WORD` whose text is not empty
 * @example
 *   for (def w in tesseract.words($rows)) {
 *       io.printf("%s %f|prec=1 at %d,%d\n", $w.text, $w.confidence, $w.left, $w.top);
 *   }
 */
export func words(rows as list of Row) as list of Row {
    def out as list of Row init [];
    for (def r in $rows) {
        if ($r.level == LEVEL_WORD and $r.text != "") {
            $out[] = $r;
        }
    }
    return $out;
}
