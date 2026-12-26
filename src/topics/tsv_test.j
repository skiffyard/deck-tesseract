# SPDX-License-Identifier: LGPL-3.0-only
# SPDX-FileCopyrightText: Copyright (C) 2026 mplx <mplx@jennifer-lang.dev>
# pragma-jennifer-version: >=0.31.0

# tesseract - white-box tests for the tsv topic. Spliced into
# tesseract_test.j via include.

func testParseTsvReadsEachRecording() {
    for (def rec in [TSV_V55, TSV_V53, TSV_V41]) {
        def rows as list of Row init parseTsv(recorded($rec));
        testing.assertEqual(len($rows), 12);
        def page as Row init $rows[0];
        testing.assertEqual($page.level, LEVEL_PAGE);
        testing.assertEqual([$page.left, $page.top, $page.width, $page.height], [0, 0, 900, 170]);
        testing.assertEqual($page.confidence, -1.0);
        testing.assertEqual($page.text, "");
        def first as Row init $rows[4];
        testing.assertEqual($first.level, LEVEL_WORD);
        testing.assertEqual(
            [$first.page, $first.block, $first.paragraph, $first.line, $first.word],
            [1, 1, 1, 1, 1]);
        testing.assertEqual(
            [$first.left, $first.top, $first.width, $first.height],
            [30, 39, 72, 32]);
        testing.assertEqual($first.text, "The");
        testing.assertTrue($first.confidence > 90.0 and $first.confidence <= 100.0);
    }
    testing.assertEqual(parseTsv(recorded(TSV_V55))[4].confidence, 95.700455);
    testing.assertEqual(parseTsv(recorded(TSV_V41))[4].confidence, 96.0);
}

func testWordsKeepsTheWordRows() {
    def texts as list of string init [];
    for (def w in words(parseTsv(recorded(TSV_V55)))) {
        $texts[] = $w.text;
    }
    testing.assertEqual($texts, ["The", "quick", "brown", "fox", "Grüße", "aus", "Innsbruck"]);
    def empty as Row init Row{
        level: LEVEL_WORD,
        page: 1,
        block: 1,
        paragraph: 1,
        line: 1,
        word: 1,
        left: 0,
        top: 0,
        width: 1,
        height: 1,
        confidence: -1.0,
        text: ""
    };
    testing.assertEqual(len(words([$empty])), 0);
}

func testParseTsvTakesAHeadLineAlone() {
    testing.assertEqual(len(parseTsv(TSV_HEAD + "\n")), 0);
}

func testParseTsvRefusesWhatTesseractDoesNotWrite() {
    def row as string init "5\t1\t1\t1\t1\t1\t30\t39\t72\t32\t95.7\tThe";
    def bad as list of string init [
        "",
        TSV_HEAD,
        TSV_HEAD + "\n" + $row,
        "level\tpage\n" + $row + "\n",
        TSV_HEAD + "\t\n",
        TSV_HEAD + "\n5\t1\t1\t1\t1\t1\t30\t39\t72\t32\t95.7\n",
        TSV_HEAD + "\n" + $row + "\textra\n",
        TSV_HEAD + "\n0\t1\t0\t0\t0\t0\t0\t0\t9\t9\t-1\t\n",
        TSV_HEAD + "\n6\t1\t0\t0\t0\t0\t0\t0\t9\t9\t-1\t\n",
        TSV_HEAD + "\n5\t1\t1\t1\t1\t1\t-30\t39\t72\t32\t95.7\tThe\n",
        TSV_HEAD + "\n5\t1\t1\t1\t1\t01\t30\t39\t72\t32\t95.7\tThe\n",
        TSV_HEAD + "\n5\t1\t1\t1\t1\t1\t30\t39\t72\t32\t101\tThe\n",
        TSV_HEAD + "\n5\t1\t1\t1\t1\t1\t30\t39\t72\t32\t100.5\tThe\n",
        TSV_HEAD + "\n5\t1\t1\t1\t1\t1\t30\t39\t72\t32\tabc\tThe\n",
        TSV_HEAD + "\n5\t1\t1\t1\t1\t1\t30\t39\t72\t32\t-2\tThe\n",
        TSV_HEAD + "\n4\t1\t1\t1\t1\t0\t30\t39\t72\t32\t-1\tline\n",
        TSV_HEAD + "\n4\t1\t1\t1\t1\t0\t30\t39\t72\t32\t90\t\n",
        TSV_HEAD + "\n5\t1\t1\t1\t1\t1\t30\t39\t72\t32\t95.7\tT\rhe\n",
        TSV_HEAD + "\n\n"
    ];
    for (def s in $bad) {
        try {
            parseTsv($s);
            missed($s);
        } catch (e) {
            assertTesseract($e, "data");
        }
    }
    def good as list of Row init parseTsv(TSV_HEAD + "\n" + $row + "\n" +
        "5\t1\t1\t1\t1\t2\t0\t0\t1\t1\t100.000000\ta b\n");
    testing.assertEqual($good[1].text, "a b");
    testing.assertEqual($good[1].confidence, 100.0);
}

func testParseTsvChecksTheNumbersAgainstTheLevel() {
    def bad as list of string init [
        "5\t0\t1\t1\t1\t1\t30\t39\t72\t32\t95.7\tThe",
        "5\t1\t1\t1\t1\t0\t30\t39\t72\t32\t95.7\tThe",
        "5\t1\t0\t1\t1\t1\t30\t39\t72\t32\t95.7\tThe",
        "1\t1\t1\t0\t0\t0\t0\t0\t9\t9\t-1\t",
        "1\t0\t0\t0\t0\t0\t0\t0\t9\t9\t-1\t",
        "2\t1\t1\t1\t0\t0\t0\t0\t9\t9\t-1\t",
        "3\t1\t1\t0\t0\t0\t0\t0\t9\t9\t-1\t",
        "4\t1\t1\t1\t1\t1\t0\t0\t9\t9\t-1\t"
    ];
    for (def row in $bad) {
        try {
            parseTsv(TSV_HEAD + "\n" + $row + "\n");
            missed($row);
        } catch (e) {
            assertTesseract($e, "data");
            testing.assertTrue(strings.contains($e.message, "row has "));
        }
    }
    def good as list of string init [
        "1\t1\t0\t0\t0\t0\t0\t0\t9\t9\t-1\t",
        "2\t1\t1\t0\t0\t0\t0\t0\t9\t9\t-1\t",
        "3\t1\t1\t1\t0\t0\t0\t0\t9\t9\t-1\t",
        "4\t1\t1\t1\t1\t0\t0\t0\t9\t9\t-1\t",
        "5\t2\t3\t4\t5\t6\t0\t0\t9\t9\t95.7\tThe"
    ];
    testing.assertEqual(len(parseTsv(TSV_HEAD + "\n" + strings.join($good, "\n") + "\n")), 5);
}
