# SPDX-License-Identifier: LGPL-3.0-only
# SPDX-FileCopyrightText: Copyright (C) 2026 mplx <mplx@jennifer-lang.dev>
# pragma-jennifer-version: >=0.31.0

# tesseract - white-box tests for the options topic. Spliced into
# tesseract_test.j via include.

func testOptionsAreTesseractsDefaults() {
    def o as Options init Options{};
    checkOptions($o);
    testing.assertEqual(len(optionArgs($o)), 0);
    testing.assertEqual(wanted($o), ["eng"]);
}

func testOptionArgsSpellEveryField() {
    def o as Options init Options{};
    $o.languages = ["eng", "deu", "script/Latin"];
    $o.psm = 6;
    $o.engine = "lstm";
    $o.dpi = 300;
    $o.variables = {"preserve_interword_spaces": "1", "page_separator": "", "a_b": "x=y z"};
    checkOptions($o);
    testing.assertEqual(
        optionArgs($o),
        [
            "-l",
            "eng+deu+script/Latin",
            "--psm",
            "6",
            "--oem",
            "1",
            "--dpi",
            "300",
            "-c",
            "a_b=x=y z",
            "-c",
            "page_separator=",
            "-c",
            "preserve_interword_spaces=1"
        ]);
    def codes as list of string init [];
    for (def name in ["legacy", "lstm", "combined", "default"]) {
        $o = Options{};
        $o.engine = $name;
        $codes[] = optionArgs($o)[1];
    }
    testing.assertEqual($codes, ["0", "1", "2", "3"]);
}

/**
 * Options with one field broken.
 *
 * @param i {int} which one
 * @return {Options} the options
 */
func badOptions(i as int) {
    def o as Options init Options{};
    match ($i) {
        when 0 { $o.languages = ["eng", "eng"]; }
        when 1 { $o.languages = ["eng;rm"]; }
        when 2 { $o.languages = ["-l"]; }
        when 3 { $o.psm = 14; }
        when 4 { $o.psm = -1; }
        when 5 { $o.engine = "fast"; }
        when 6 { $o.dpi = MIN_DPI - 1; }
        when 7 { $o.dpi = MAX_DPI + 1; }
        when 8 { $o.variables = {"9lives": "1"}; }
        when 9 { $o.variables = {"a-b": "1"}; }
        when 10 { $o.variables = {"debug_file": "/tmp/x"}; }
        when 11 { $o.variables = {"tessedit_create_txt": "0"}; }
        when 12 { $o.variables = {"tessedit_pageseg_mode": "6"}; }
        when 13 { $o.variables = {"page_separator": "a\nb"}; }
        when 14 { $o.variables = {"page_separator": "a\u0000b"}; }
        when 15 { $o.variables = {"x": strings.replicate("y", MAX_VARIABLE_VALUE + 1)}; }
        when 16 { $o.variables = {strings.replicate("x", MAX_VARIABLE_NAME + 1): "1"}; }
        when 17 { $o.variables = {"tessedit_write_params_to_file": "/tmp/x"}; }
        when 18 { $o.variables = {"tessedit_dump_pageseg_images": "1"}; }
        else { $o.variables = {"": "1"}; }
    }
    return $o;
}

func testCheckOptionsRefusesEveryBrokenField() {
    for (def i in 0..20) {
        try {
            checkOptions(badOptions($i));
            missed("options " + convert.toString($i));
        } catch (e) {
            assertTesseract($e, "input");
        }
    }
    def o as Options init Options{};
    $o.psm = 13;
    $o.dpi = MIN_DPI;
    $o.variables = {"x": strings.replicate("y", MAX_VARIABLE_VALUE)};
    checkOptions($o);
    $o.psm = 1;
    $o.dpi = MAX_DPI;
    checkOptions($o);
}

func testCheckInstalledRefusesAMissingPack() {
    def t as Tesseract init Tesseract{};
    $t.languages = ["eng", "osd"];
    def o as Options init Options{};
    checkInstalled($t, $o);
    $o.languages = ["eng", "deu"];
    try {
        checkInstalled($t, $o);
        missed("deu");
    } catch (e) {
        assertTesseract($e, "language");
        testing.assertTrue(strings.contains($e.message, "\"deu\""));
    }
    $t.languages = ["osd"];
    try {
        checkInstalled($t, Options{});
        missed("eng");
    } catch (e) {
        assertTesseract($e, "language");
    }
}

# --- the image -------------------------------------------------------------------

func testImageFileAndImageBytesSetOneField() {
    def f as Image init imageFile("a.png");
    testing.assertEqual($f.path, "a.png");
    testing.assertEqual(len($f.data), 0);
    def b as Image init imageBytes(record(IMAGE_PNG));
    testing.assertEqual($b.path, "");
    testing.assertEqual(len($b.data), len(record(IMAGE_PNG)));
}

func testFormatOfKnowsEachMagic() {
    def cases as map of string to string init {
        "89504e470d0a1a0a0000": "png",
        "ffd8ffe000104a464946": "jpeg",
        "49492a0008000000": "tiff",
        "4d4d002a00000008": "tiff",
        "424d36000000": "bmp",
        "474946383961": "gif",
        "474946383761": "gif",
        "50360a": "pnm",
        "503420": "pnm",
        "524946462400000057454250": "webp",
        "0000000c6a5020200d0a870a": "jp2",
        "ff4fff51": "jp2",
        "255044462d312e35": "pdf",
        "50380a": "",
        "52494646240000005741564500": "",
        "6e6f7420616e20696d616765": "",
        "": ""
    };
    for (def hex in maps.keys($cases)) {
        testing.assertEqual(formatOf(encoding.fromText("hex", $hex)), $cases[$hex]);
    }
}

func testCheckImageRefusesWhatIsNotAnImage() {
    def d as string init fakeDir();
    defer fs.removeAll($d);
    fs.writeString($d + "/list.txt", "/etc/passwd\n");
    fs.writeString($d + "/doc.pdf", "%PDF-1.5\n");
    def none as bytes;
    def refused as list of Image init [
        Image{path: "", data: $none},
        Image{path: $d + "/image.png", data: record(IMAGE_PNG)},
        imageBytes(encoding.encode("utf-8", "/etc/passwd\n")),
        imageBytes(encoding.encode("utf-8", "%PDF-1.5\n")),
        imageFile($d + "/no-such.png"),
        imageFile($d),
        imageFile($d + "/list.txt"),
        imageFile($d + "/doc.pdf"),
        imageFile($d + "/a\nb.png")
    ];
    for (def img in $refused) {
        try {
            checkImage($img);
            missed("image " + $img.path);
        } catch (e) {
            assertTesseract($e, "input");
        }
    }
    try {
        checkImage(imageFile($d + "/doc.pdf"));
    } catch (e) {
        testing.assertTrue(strings.contains($e.message, "is a PDF"));
    }
    fs.writeBytes($d + "/ok.png", record(IMAGE_PNG));
    checkImage(imageFile($d + "/ok.png"));
    checkImage(imageBytes(record(IMAGE_PNG)));
    checkImage(imageBytes(encoding.fromText("hex", "ffd8ff")));
}

func testImageArgIsAbsoluteOrStdin() {
    testing.assertEqual(imageArg(imageFile("/x/stdin")), "/x/stdin");
    testing.assertEqual(imageArg(imageFile("stdin")), path.join(os.cwd(), "stdin"));
    testing.assertEqual(imageArg(imageFile("-")), path.join(os.cwd(), "-"));
    testing.assertEqual(imageArg(imageBytes(record(IMAGE_PNG))), "stdin");
    testing.assertEqual(imageArg(imageFile("./a//b.png")), path.join(os.cwd(), "a/b.png"));
    # behind a link, a/../b.png is not b.png
    testing.assertEqual(imageArg(imageFile("a/../b.png")), os.cwd() + "/a/../b.png");
}

func testFileVariablesAreAbsolute() {
    def o as Options init Options{
        variables: {"user_words_file": "w.txt", "user_patterns_file": "", "page_separator": "a"}
    };
    testing.assertEqual(
        optionArgs($o),
        [
            "-c",
            "page_separator=a",
            "-c",
            "user_patterns_file=",
            "-c",
            "user_words_file=" + path.join(os.cwd(), "w.txt")
        ]);
}
