# SPDX-License-Identifier: LGPL-3.0-only
# SPDX-FileCopyrightText: Copyright (C) 2026 mplx <mplx@jennifer-lang.dev>
# pragma-jennifer-version: >=0.31.0

# tesseract - white-box tests for the ocr topic. Spliced into
# tesseract_test.j via include.

/**
 * Give the fake the recorded page outputs of one version.
 *
 * @param d {string} the fake's directory
 * @param tag {string} `"55"`, `"53"` or `"41"`
 */
func pages(d as string, tag as string) {
    def recs as map of string to list of list of string init {
        "55": [TEXT_V55, TSV_V55, HOCR_V55, ALTO_V55, OCR_ERR_V55],
        "53": [TEXT_V53, TSV_V53, HOCR_V53, ALTO_V53, OCR_ERR_V53],
        "41": [TEXT_V41, TSV_V41, HOCR_V41, ALTO_V41, OCR_ERR_V41]
    };
    def r as list of list of string init $recs[$tag];
    fs.writeBytes($d + "/page.txt", record($r[0]));
    fs.writeBytes($d + "/page.tsv", record($r[1]));
    fs.writeBytes($d + "/page.hocr", record($r[2]));
    fs.writeBytes($d + "/page.xml", record($r[3]));
    fs.writeBytes($d + "/page.pdf", record(PDF_V55));
    answer($d, "ocr", "", recorded($r[4]), 0);
}

/**
 * The options of the recordings: English and German, mode 3.
 *
 * @return {Options} the options
 */
func recordedOptions() {
    def o as Options init Options{};
    $o.languages = ["eng", "deu"];
    $o.psm = 3;
    return $o;
}

func testRecognizeRendersEveryFormatInOneRun() {
    def d as string init fakeDir();
    defer fs.removeAll($d);
    for (def tag in ["55", "53", "41"]) {
        fs.removeAll($d + "/argv.log");
        pages($d, $tag);
        def out as Output init recognize(
            fake($d),
            imageBytes(record(IMAGE_PNG)),
            ["pdf", "alto", "hocr", "tsv", "text"],
            recordedOptions());
        testing.assertTrue(strings.startsWith(
            $out.text,
            "The quick brown fox\nGrüße aus Innsbruck\n"));
        testing.assertEqual(len($out.rows), 12);
        testing.assertTrue(strings.contains($out.hocr, "ocrx_word"));
        testing.assertTrue(strings.contains($out.alto, "<alto xmlns="));
        testing.assertEqual($out.pdf, record(PDF_V55));
        def argv as list of string init calls($d)[0];
        testing.assertEqual($argv[0], "stdin");
        testing.assertTrue(strings.endsWith($argv[1], "/out/page"));
        testing.assertEqual(
            $argv[2..],
            ["-l", "eng+deu", "--psm", "3", "txt", "tsv", "hocr", "alto", "pdf"]);
    }
    testing.assertEqual(
        recognize(fake($d), imageBytes(record(IMAGE_PNG)), ["text"]).text,
        recorded(TEXT_V41));
}

func testImageBytesGoToStandardInput() {
    def d as string init fakeDir();
    defer fs.removeAll($d);
    def saved as string init os.getEnv("TMPDIR");
    def had as bool init os.hasEnv("TMPDIR");
    os.setEnv("TMPDIR", $d + "/tmp");
    fs.mkdir($d + "/tmp");
    pages($d, "55");
    def failed as string init "";
    try {
        text(fake($d), imageBytes(record(IMAGE_PNG)));
    } catch (e) {
        $failed = $e.message;
    }
    def left as list of string init fs.list($d + "/tmp");
    if ($had) {
        os.setEnv("TMPDIR", $saved);
    } else {
        os.unsetEnv("TMPDIR");
    }
    testing.assertEqual($failed, "");
    testing.assertEqual(len($left), 0);
    testing.assertEqual(calls($d)[0][0], "stdin");
    testing.assertEqual(fs.readBytes($d + "/image.seen"), record(IMAGE_PNG));
}

func testAnUnreadableImageIsReasonInput() {
    def d as string init fakeDir();
    defer fs.removeAll($d);
    fs.writeBytes($d + "/scan.png", record(IMAGE_PNG));
    fs.chmod($d + "/scan.png", 0o000);
    defer fs.chmod($d + "/scan.png", 0o600);
    try {
        text(fake($d), imageFile($d + "/scan.png"));
        missed("an unreadable image");
    } catch (e) {
        assertTesseract($e, "input");
        testing.assertTrue(strings.contains($e.message, "cannot read the image"));
    }
    testing.assertEqual(len(calls($d)), 0);
}

func testAnImageFileIsPassedWhereItIs() {
    def d as string init fakeDir();
    defer fs.removeAll($d);
    pages($d, "55");
    fs.writeBytes($d + "/scan.png", record(IMAGE_PNG));
    def t as Tesseract init fake($d);
    $t.tessdata = $d;
    testing.assertEqual(text($t, imageFile($d + "/scan.png")), recorded(TEXT_V55));
    testing.assertEqual(calls($d)[0][..3], ["--tessdata-dir", $d, $d + "/scan.png"]);
    testing.assertEqual(calls($d)[0][4..], ["txt"]);
}

/**
 * An absolute path as a relative one that leaves the current directory.
 *
 * @param p {string} the path
 * @return {string} the relative path
 */
func relative(p as string) {
    return strings.replicate("../", 40) + $p[1..];
}

func testTheImageCheckedIsTheImageRead() {
    # link -> real/sub, so link/../img.png is real/img.png, not img.png
    def d as string init fakeDir();
    defer fs.removeAll($d);
    pages($d, "55");
    fs.mkdirAll($d + "/real/sub");
    os.run(["ln", "-s", "real/sub", $d + "/link"]);
    fs.writeBytes($d + "/real/img.png", record(IMAGE_PNG));
    fs.writeString($d + "/img.png", "/etc/hostname\n");
    text(fake($d), imageFile(relative($d + "/link/../img.png")));
    testing.assertTrue(fs.readBytes($d + "/image.seen") == record(IMAGE_PNG));
}

func testTheProgramRunsInTheScratchDirectory() {
    def d as string init fakeDir();
    defer fs.removeAll($d);
    pages($d, "55");
    fs.writeBytes($d + "/scan.png", record(IMAGE_PNG));
    # program, tessdata, image and TESSDATA_PREFIX still name the same files
    def t as Tesseract init fake($d);
    $t.program = relative($d + "/bin/tesseract");
    $t.tessdata = relative($d + "/bin");
    def saved as string init os.getEnv("TESSDATA_PREFIX");
    def had as bool init os.hasEnv("TESSDATA_PREFIX");
    os.setEnv("TESSDATA_PREFIX", relative($d + "/bin"));
    def seen as string init "";
    def failed as string init "";
    try {
        $seen = text($t, imageFile(relative($d + "/scan.png")));
    } catch (e) {
        $failed = $e.message;
    }
    if ($had) {
        os.setEnv("TESSDATA_PREFIX", $saved);
    } else {
        os.unsetEnv("TESSDATA_PREFIX");
    }
    testing.assertEqual($failed, "");
    testing.assertEqual($seen, recorded(TEXT_V55));
    def argv as list of string init calls($d)[0];
    testing.assertEqual($argv[1], os.cwd() + "/" + relative($d + "/bin"));
    testing.assertEqual(fs.readString($d + "/prefix.seen"), $argv[1]);
    testing.assertTrue(strings.endsWith(
        strings.trim(fs.readString($d + "/cwd.seen")),
        path.dir($argv[3])));
    # a file written by a relative name counts against the cap and is removed
    fs.writeString($d + "/stray", "5000");
    $t.maxOutput = 4000;
    try {
        text($t, imageFile($d + "/scan.png"));
        missed("a stray file past the cap");
    } catch (e) {
        testing.assertEqual($e.kind, "limit");
    }
}

func testEachFormatHasItsCall() {
    def d as string init fakeDir();
    defer fs.removeAll($d);
    pages($d, "55");
    def t as Tesseract init fake($d);
    def img as Image init imageBytes(record(IMAGE_PNG));
    def o as Options init recordedOptions();
    testing.assertEqual(text($t, $img, $o), recorded(TEXT_V55));
    testing.assertEqual(tsv($t, $img, $o), parseTsv(recorded(TSV_V55)));
    testing.assertEqual(hocr($t, $img, $o), recorded(HOCR_V55));
    testing.assertEqual(alto($t, $img, $o), recorded(ALTO_V55));
    testing.assertEqual(pdf($t, $img, $o), record(PDF_V55));
    def configs as list of string init [];
    for (def c in calls($d)) {
        $configs[] = lists.last($c);
    }
    testing.assertEqual($configs, ["txt", "tsv", "hocr", "alto", "pdf"]);
}

func testRecognizeDetectsWhenTheSettingsLackIt() {
    def d as string init fakeDir();
    defer fs.removeAll($d);
    pages($d, "53");
    answer($d, "version", recorded(VERSION_V53), "", 0);
    answer($d, "langs", recorded(LANGS_V53), "", 0);
    def t as Tesseract init Tesseract{};
    $t.program = $d + "/bin/tesseract";
    text($t, imageBytes(record(IMAGE_PNG)), recordedOptions());
    def c as list of list of string init calls($d);
    testing.assertEqual(len($c), 3);
    testing.assertEqual($c[0], ["--version"]);
    testing.assertEqual($c[1], ["--list-langs"]);
}

func testRecognizeRefusesBeforeItRuns() {
    def d as string init fakeDir();
    defer fs.removeAll($d);
    pages($d, "55");
    def t as Tesseract init fake($d);
    def img as Image init imageBytes(record(IMAGE_PNG));
    def o as Options init Options{};
    $o.languages = ["eng", "fra"];
    try {
        text($t, $img, $o);
        missed("fra");
    } catch (e) {
        assertTesseract($e, "language");
    }
    for (def formats in [[], ["txt"], ["text", "text"]]) {
        try {
            recognize($t, $img, $formats);
            missed("formats");
        } catch (e) {
            assertTesseract($e, "input");
        }
    }
    $o = Options{};
    $o.psm = 99;
    try {
        text($t, $img, $o);
        missed("psm 99");
    } catch (e) {
        assertTesseract($e, "input");
    }
    try {
        text($t, imageBytes(encoding.encode("utf-8", "/etc/passwd\n")));
        missed("an image list");
    } catch (e) {
        assertTesseract($e, "input");
    }
    $t.version = "6.1.0";
    try {
        text($t, $img);
        missed("6.1.0");
    } catch (e) {
        assertTesseract($e, "version");
    }
    testing.assertEqual(len(calls($d)), 0);
}

func testALanguagePackThatFailsToLoadIsReasonLanguage() {
    def d as string init fakeDir();
    defer fs.removeAll($d);
    def t as Tesseract init fake($d);
    $t.languages = ["eng", "xyz"];
    def o as Options init Options{};
    $o.languages = ["xyz"];
    def img as Image init imageBytes(record(IMAGE_PNG));
    for (def rec in [MISSING_ERR_V55, MISSING_ERR_V53, MISSING_ERR_V41]) {
        answer($d, "ocr", "", recorded($rec), 1);
        try {
            text($t, $img, $o);
            missed("xyz");
        } catch (e) {
            assertTesseract($e, "language");
            def err as TesseractError init $e;
            testing.assertEqual($err.exitCode, 1);
            testing.assertTrue(strings.contains($err.stderr, "Failed loading language 'xyz'"));
        }
    }
    $o.languages = ["eng", "xyz"];
    for (def rec in [PARTIAL_ERR_V55, PARTIAL_ERR_V53, PARTIAL_ERR_V41]) {
        pages($d, "55");
        answer($d, "ocr", "", recorded($rec), 0);
        try {
            text($t, $img, $o);
            missed("eng+xyz");
        } catch (e) {
            assertTesseract($e, "language");
            testing.assertEqual($e.message, "tesseract: Failed loading language 'xyz'");
        }
    }
}

func testAVariableTesseractDidNotSetIsReasonOption() {
    def d as string init fakeDir();
    defer fs.removeAll($d);
    pages($d, "55");
    def o as Options init Options{};
    $o.variables = {"nosuchvariable": "1"};
    for (def rec in [BADVAR_ERR_V55, BADVAR_ERR_V53, BADVAR_ERR_V41]) {
        answer($d, "ocr", "", recorded($rec), 0);
        try {
            text(fake($d), imageBytes(record(IMAGE_PNG)), $o);
            missed("nosuchvariable");
        } catch (e) {
            assertTesseract($e, "option");
            def err as TesseractError init $e;
            testing.assertEqual($err.stderr, recorded($rec));
        }
    }
    testing.assertEqual(calls($d)[0][2..], ["-c", "nosuchvariable=1", "txt"]);
}

func testAFailedRunIsReasonExitWithItsErrorOutput() {
    def d as string init fakeDir();
    defer fs.removeAll($d);
    for (def rec in [NOTIMAGE_ERR_V55, NOTIMAGE_ERR_V53, NOTIMAGE_ERR_V41]) {
        answer($d, "ocr", "", recorded($rec), 1);
        try {
            text(fake($d), imageBytes(record(IMAGE_PNG)));
            missed("exit 1");
        } catch (e) {
            assertTesseract($e, "exit");
            testing.assertEqual($e.message, "tesseract: exit 1: Error during processing.");
            def err as TesseractError init $e;
            testing.assertEqual($err.exitCode, 1);
            testing.assertEqual($err.stderr, recorded($rec));
        }
    }
}

func testOutputThatIsNotWhatTesseractWritesIsReasonData() {
    def d as string init fakeDir();
    defer fs.removeAll($d);
    def t as Tesseract init fake($d);
    def img as Image init imageBytes(record(IMAGE_PNG));
    try {
        text($t, $img);
        missed("no output");
    } catch (e) {
        assertTesseract($e, "data");
        testing.assertTrue(strings.contains($e.message, "no text output"));
    }
    fs.writeBytes($d + "/page.txt", encoding.fromText("hex", "41ff0a"));
    fs.writeString($d + "/page.pdf", "<html>\n");
    fs.writeString($d + "/page.tsv", "level\n");
    def checks as list of string init ["text", "pdf", "tsv"];
    for (def f in $checks) {
        try {
            recognize($t, $img, [$f]);
            missed($f);
        } catch (e) {
            assertTesseract($e, "data");
        }
    }
}

func testTheCapCoversTheRenderedFiles() {
    def d as string init fakeDir();
    defer fs.removeAll($d);
    def t as Tesseract init fake($d);
    $t.maxOutput = 4096;
    fs.writeString($d + "/ocr.big", "100000");
    def start as time.Time init time.now();
    try {
        text($t, imageBytes(record(IMAGE_PNG)));
        missed("the cap");
    } catch (e) {
        testing.assertEqual($e.kind, "limit");
        testing.assertTrue(strings.contains($e.message, "page.txt"));
    }
    testing.assertTrue(since($start) < 4000);
}

func testTheDeadlineCoversARecognition() {
    def d as string init fakeDir();
    defer fs.removeAll($d);
    def t as Tesseract init fake($d);
    $t.timeoutMs = 200;
    fs.writeString($d + "/ocr.sleep", "30");
    try {
        text($t, imageBytes(record(IMAGE_PNG)));
        missed("the deadline");
    } catch (e) {
        testing.assertEqual($e.kind, "timeout");
    }
    testing.assertTrue(gone($d + "/child.pid"));
}
