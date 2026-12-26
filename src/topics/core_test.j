# SPDX-License-Identifier: LGPL-3.0-only
# SPDX-FileCopyrightText: Copyright (C) 2026 mplx <mplx@jennifer-lang.dev>
# pragma-jennifer-version: >=0.31.0

# tesseract - white-box tests for the core topic, and the helpers every
# topic's tests share. Spliced into tesseract_test.j via include.

include "fixtures/fake_test.j";
include "fixtures/records_test.j";

/**
 * Mark a call that should have thrown. The error reaches the test's own
 * `catch`, whose assertions on kind and reason then fail.
 *
 * @param what {string} what got through
 * @throws {Error} always, with `kind` `"missed"`
 */
func missed(what as string) {
    throw Error{kind: "missed", message: $what};
}

/**
 * The bytes of a recording.
 *
 * @param chunks {list of string} the constant from records_test.j
 * @return {bytes} the bytes
 */
func record(chunks as list of string) {
    return encoding.fromText("base64", strings.join($chunks, ""));
}

/**
 * The text of a recording.
 *
 * @param chunks {list of string} the constant from records_test.j
 * @return {string} the text
 */
func recorded(chunks as list of string) {
    return encoding.decode("utf-8", record($chunks));
}

/**
 * A fresh directory for the fake, made the one it uses: the fake
 * `tesseract` in its `bin/`, and settings that run it by path.
 *
 * @return {string} the directory; remove it with `fs.removeAll`
 */
func fakeDir() {
    def d as string init fs.realpath(fs.makeTempDir("", "tesseract-test-"));
    os.setEnv("FAKE_TESSERACT_DIR", $d);
    fs.mkdir($d + "/bin");
    fs.writeString($d + "/bin/tesseract", FAKE_TESSERACT);
    fs.chmod($d + "/bin/tesseract", 0o755);
    return $d;
}

/**
 * Settings that run the fake by path, with version and languages known so
 * no call runs `detect`.
 *
 * @param d {string} the fake's directory
 * @return {Tesseract} the settings
 */
func fake(d as string) {
    return Tesseract{
        program: $d + "/bin/tesseract",
        version: "5.5.0",
        languages: ["deu", "eng", "osd"]
    };
}

/**
 * Give the fake its answer for a key.
 *
 * @param d {string} the fake's directory
 * @param key {string} `version`, `langs` or `ocr`
 * @param out {string} its standard output
 * @param err {string} its error output
 * @param code {int} its exit code
 */
func answer(d as string, key as string, out as string, err as string, code as int) {
    fs.writeString($d + "/" + $key + ".out", $out);
    fs.writeString($d + "/" + $key + ".err", $err);
    fs.writeString($d + "/" + $key + ".exit", convert.toString($code));
}

/**
 * Every argument list the fake was called with, in order.
 *
 * @param d {string} the fake's directory
 * @return {list of list of string} each call's arguments
 */
func calls(d as string) {
    def out as list of list of string init [];
    if (not fs.exists($d + "/argv.log")) {
        return $out;
    }
    def current as list of string init [];
    def lines as list of string init strings.split(fs.readString($d + "/argv.log"), "\n");
    for (def i in 0..len($lines) - 1) {
        if ($lines[$i] == "----") {
            $out[] = $current;
            $current = [];
        } else {
            $current[] = $lines[$i];
        }
    }
    return $out;
}

/**
 * Assert that a call threw a tesseract error with a reason.
 *
 * @param e {TesseractError} the caught error
 * @param reason {string} the reason expected
 */
func assertTesseract(e as TesseractError, reason as string) {
    testing.assertEqual($e.kind, "tesseract");
    testing.assertEqual($e.reason, $reason);
    testing.assertTrue(strings.startsWith($e.message, "tesseract: "));
}

# exits 0 while process $1 runs. `kill` is the shell's own: a slim image has no
# such program. A zombie counts as gone: in a container whose first process
# does not reap, a killed orphan stays one
def const RUNNING as string init 'kill -0 "$1" 2>/dev/null || exit 1
[ -r "/proc/$1/stat" ] || exit 0
read -r stat < "/proc/$1/stat"
case "${stat##*) }" in Z*) exit 1 ;; esac';

/**
 * Whether a process is still running.
 *
 * @param pidFile {string} the file holding its pid
 * @return {bool} whether it runs, a zombie not counted
 */
func alive(pidFile as string) {
    def pid as string init strings.trim(fs.readString($pidFile));
    return os.run(["sh", "-c", RUNNING, "sh", $pid]).exitCode == 0;
}

/**
 * Whether the process in a pid file is gone, polling for up to 2 s.
 *
 * @param pidFile {string} the file holding the pid
 * @return {bool} true once the process is gone
 */
func gone(pidFile as string) {
    for (def i in 0..40) {
        if (not alive($pidFile)) {
            return true;
        }
        time.sleep(time.fromMilliseconds(50));
    }
    return false;
}

/**
 * Milliseconds since a start time.
 *
 * @param start {time.Time} the start
 * @return {int} the milliseconds
 */
func since(start as time.Time) {
    return time.milliseconds(time.sub(time.now(), $start));
}

# --- the settings ----------------------------------------------------------------

func testTheSettingsDefaults() {
    def t as Tesseract init Tesseract{};
    testing.assertEqual($t.program, "tesseract");
    testing.assertEqual($t.tessdata, "");
    testing.assertEqual($t.timeoutMs, 0);
    testing.assertEqual($t.maxOutput, 0);
    testing.assertEqual($t.version, "");
    testing.assertEqual(len($t.languages), 0);
}

/**
 * Settings with one field broken.
 *
 * @param i {int} which one
 * @return {Tesseract} the settings
 */
func badSettings(i as int) {
    def t as Tesseract init Tesseract{};
    match ($i) {
        when 0 { $t.program = ""; }
        when 1 { $t.program = "tess\neract"; }
        when 2 { $t.tessdata = "/no/such/tessdata"; }
        when 3 { $t.tessdata = "/tmp\u0001"; }
        when 4 { $t.timeoutMs = -1; }
        when 5 { $t.maxOutput = -1; }
        when 6 { $t.maxOutput = math.MAX_INT - 1; }
        when 7 { $t.version = "5"; }
        when 8 { $t.languages = ["eng", "de\tu"]; }
        else { $t.languages = [""]; }
    }
    return $t;
}

func testCheckTesseractRefusesEveryBrokenField() {
    for (def i in 0..10) {
        try {
            checkTesseract(badSettings($i));
            missed("settings " + convert.toString($i));
        } catch (e) {
            assertTesseract($e, "input");
        }
    }
    def t as Tesseract init Tesseract{};
    $t.tessdata = os.tempDir();
    $t.timeoutMs = math.MAX_INT;
    $t.maxOutput = MAX_READ;
    $t.version = "5.3.0-48-g1a2b3c";
    checkTesseract($t);
    $t.version = "10.0.0";
    $t.languages = ["eng", "chi_sim", "script/Latin"];
    checkTesseract($t);
}

func testTheOutputCapTakesMaxIntForTheMostTheDeckReads() {
    def t as Tesseract init Tesseract{};
    testing.assertEqual(outputCap($t), DEFAULT_MAX_OUTPUT);
    $t.maxOutput = math.MAX_INT;
    checkTesseract($t);
    testing.assertEqual(outputCap($t), MAX_READ);
    $t.maxOutput = MAX_READ + 1;
    try {
        checkTesseract($t);
        missed("MAX_READ + 1");
    } catch (e) {
        assertTesseract($e, "input");
    }
}

func testAVersionHasNoLeadingZeros() {
    for (def v in ["05.5.0", "5.05.0", "5.5.00", "1234567890.0.0"]) {
        try {
            versionOf("tesseract " + $v + "\n");
            missed("--version " + $v);
        } catch (e) {
            assertTesseract($e, "version");
        }
        def t as Tesseract init Tesseract{};
        $t.version = $v;
        try {
            checkTesseract($t);
            missed("version " + $v);
        } catch (e) {
            assertTesseract($e, "input");
        }
    }
    testing.assertEqual(versionOf("tesseract 5.0.10\n"), "5.0.10");
    testing.assertEqual(numbers("999999999.0.0"), [999999999, 0, 0]);
}

func testAMissingProgramIsReasonStart() {
    def t as Tesseract init Tesseract{};
    $t.program = "no-such-tesseract-for-the-deck";
    try {
        version($t);
        missed("version");
    } catch (e) {
        assertTesseract($e, "start");
        testing.assertTrue(strings.contains($e.message, "not found on PATH"));
    }
    $t.program = "/etc/hostname";
    try {
        languages($t);
        missed("languages");
    } catch (e) {
        assertTesseract($e, "start");
    }
}

# --- version -----------------------------------------------------------------

func testVersionReadsEachRecording() {
    def d as string init fakeDir();
    defer fs.removeAll($d);
    def t as Tesseract init fake($d);
    def wants as list of string init ["5.5.0", "5.3.0", "4.1.1"];
    def outs as list of list of string init [VERSION_V55, VERSION_V53, VERSION_V41];
    for (def i in 0..3) {
        answer($d, "version", recorded($outs[$i]), "", 0);
        testing.assertEqual(version($t), $wants[$i]);
    }
    testing.assertEqual(calls($d)[0], ["--version"]);
}

func testVersionChecksTheSupportedRange() {
    def d as string init fakeDir();
    defer fs.removeAll($d);
    def t as Tesseract init fake($d);
    for (def v in ["3.05.02", "4.0.0", "6.0.0", "10.1.0"]) {
        answer($d, "version", "tesseract " + $v + "\n leptonica-1.84.1\n", "", 0);
        try {
            version($t);
            missed($v);
        } catch (e) {
            assertTesseract($e, "version");
        }
    }
    for (def v in ["4.1.0", "5.0.0-alpha-20201127", "v5.4.1", "5.99.99"]) {
        answer($d, "version", "tesseract " + $v + "\n", "", 0);
        testing.assertEqual(version($t), strings.trimPrefix($v, "v"));
    }
}

func testVersionRefusesOutputThatIsNotOne() {
    def d as string init fakeDir();
    defer fs.removeAll($d);
    def t as Tesseract init fake($d);
    for (def out in [
        "",
        "Tesseract 5.5.0\n",
        "tesseract 5.5\n",
        " tesseract 5.5.0\n",
        "tesseract 5.5.0 extra\n",
        "leptonica-1.84.1\ntesseract 5.5.0\n"
    ]) {
        answer($d, "version", $out, "", 0);
        try {
            version($t);
            missed($out);
        } catch (e) {
            assertTesseract($e, "data");
        }
    }
}

func testANonZeroExitCarriesTheErrorOutput() {
    def d as string init fakeDir();
    defer fs.removeAll($d);
    def t as Tesseract init fake($d);
    answer($d, "version", "", "something\nwent wrong\n", 3);
    try {
        version($t);
        missed("exit 3");
    } catch (e) {
        assertTesseract($e, "exit");
        def err as TesseractError init $e;
        testing.assertEqual($err.exitCode, 3);
        testing.assertEqual($err.stderr, "something\nwent wrong\n");
        testing.assertEqual($err.message, "tesseract: exit 3: went wrong");
    }
}

func testAnExitWithoutErrorOutputShowsTheStandardOutput() {
    def d as string init fakeDir();
    defer fs.removeAll($d);
    def t as Tesseract init fake($d);
    answer($d, "langs", "Invalid PSM value, please enter a number between 0-13\n", "", 1);
    try {
        languages($t);
        missed("exit 1");
    } catch (e) {
        assertTesseract($e, "exit");
        testing.assertTrue(strings.contains($e.message, "Invalid PSM value"));
        def err as TesseractError init $e;
        testing.assertTrue(strings.startsWith($err.stderr, "Invalid PSM"));
    }
}

func testTheErrorOutputIsCut() {
    def d as string init fakeDir();
    defer fs.removeAll($d);
    def t as Tesseract init fake($d);
    answer($d, "version", "", strings.replicate("x", 10000) + "\n\u001b[31mred\n", 1);
    try {
        version($t);
        missed("exit 1");
    } catch (e) {
        def err as TesseractError init $e;
        testing.assertEqual(len($err.stderr), MAX_ERROR_TEXT);
        testing.assertTrue(strings.endsWith($err.message, "?[31mred"));
    }
}

func testNonUtf8ErrorOutputIsShownAsLatin1() {
    testing.assertEqual(errorText(encoding.fromText("hex", "ff41")), "\u00ffA");
    testing.assertEqual(errorText(encoding.encode("utf-8", "Grüße")), "Grüße");
}

# --- languages ---------------------------------------------------------------

func testLanguagesReadsEachRecording() {
    def d as string init fakeDir();
    defer fs.removeAll($d);
    def t as Tesseract init fake($d);
    for (def out in [LANGS_V55, LANGS_V53, LANGS_V41]) {
        answer($d, "langs", recorded($out), "", 0);
        testing.assertEqual(languages($t), ["deu", "eng", "osd"]);
    }
    answer(
        $d,
        "langs",
        "List of available languages in \"/x/\" (2):\nchi_sim\nscript/Latin\n",
        "",
        0);
    testing.assertEqual(languages($t), ["chi_sim", "script/Latin"]);
    answer($d, "langs", "List of available languages (0):\n", "", 0);
    testing.assertEqual(len(languages($t)), 0);
    testing.assertEqual(calls($d)[0], ["--list-langs"]);
}

func testLanguagesRefusesOutputThatIsNotTheList() {
    def d as string init fakeDir();
    defer fs.removeAll($d);
    def t as Tesseract init fake($d);
    for (def out in [
        "",
        "List of available languages (1):\neng",
        "eng\nosd\n",
        "List of available languages (2):\neng\n",
        "List of available languages (1):\neng\nosd\n",
        "List of available languages (1):\n\n",
        "List of available languages (1):\ne\tng\n",
        "List of available languages (x):\neng\n",
        "List of languages (1):\neng\n"
    ]) {
        answer($d, "langs", $out, "", 0);
        try {
            languages($t);
            missed($out);
        } catch (e) {
            assertTesseract($e, "data");
        }
    }
}

# Tesseract lists every *.traineddata file under the directory, whatever its
# name; one the deck cannot ask for must not keep the others from working.
func testLanguagesListsEveryPackFile() {
    def d as string init fakeDir();
    defer fs.removeAll($d);
    def t as Tesseract init fake($d);
    def names as list of string init [".hid", "a/b/x-y", "eng", "eng (copy)", "frak2021_1.069"];
    answer(
        $d,
        "langs",
        "List of available languages (5):\n" + strings.join($names, "\n") + "\n",
        "",
        0);
    testing.assertEqual(languages($t), $names);
    $t.languages = $names;
    checkTesseract($t);
}

func testALanguageIsAPackPath() {
    for (def name in ["eng", "script/Latin", "a/b/x-y", "frak2021_1.069"]) {
        checkLanguage($name);
    }
    for (def name in [
        "",
        "..",
        "../eng",
        "a/../eng",
        "/eng",
        "eng/",
        "-l",
        ".hid",
        "a//b",
        "a+b",
        "~eng",
        "e ng",
        "eng\n"
    ]) {
        try {
            checkLanguage($name);
            missed($name);
        } catch (e) {
            assertTesseract($e, "input");
        }
    }
}

func testAnOversizedLanguageCountIsData() {
    for (def head in [
        "List of available languages (99999999999999999999):",
        "List of available languages (1234567890):",
        "List of available languages (01):"
    ]) {
        try {
            languagesOf($head + "\neng\n");
            missed($head);
        } catch (e) {
            assertTesseract($e, "data");
        }
    }
    testing.assertEqual(languagesOf("List of available languages (0):\n"), []);
}

func testTheTessdataDirectoryComesFirst() {
    def d as string init fakeDir();
    defer fs.removeAll($d);
    def t as Tesseract init fake($d);
    $t.tessdata = $d;
    answer($d, "langs", recorded(LANGS_V55), "", 0);
    languages($t);
    testing.assertEqual(calls($d)[0], ["--tessdata-dir", $d, "--list-langs"]);
}

# --- detect --------------------------------------------------------------------

func testDetectFillsVersionAndLanguages() {
    def d as string init fakeDir();
    defer fs.removeAll($d);
    def t as Tesseract init Tesseract{};
    $t.program = $d + "/bin/tesseract";
    answer($d, "version", recorded(VERSION_V41), "", 0);
    answer($d, "langs", recorded(LANGS_V41), "", 0);
    def got as Tesseract init detect($t);
    testing.assertEqual($got.version, "4.1.1");
    testing.assertEqual($got.languages, ["deu", "eng", "osd"]);
    testing.assertEqual(len(calls($d)), 2);
}

func testResolvedDetectsOnlyWhatIsMissing() {
    def d as string init fakeDir();
    defer fs.removeAll($d);
    def t as Tesseract init fake($d);
    resolved($t);
    testing.assertEqual(len(calls($d)), 0);
    answer($d, "version", recorded(VERSION_V55), "", 0);
    answer($d, "langs", recorded(LANGS_V55), "", 0);
    $t.languages = [];
    testing.assertEqual(resolved($t).languages, ["deu", "eng", "osd"]);
    testing.assertEqual(len(calls($d)), 2);
    $t = fake($d);
    $t.version = "3.5.0";
    try {
        resolved($t);
        missed("3.5.0");
    } catch (e) {
        assertTesseract($e, "version");
    }
}

# --- running -------------------------------------------------------------------

func testTheDeadlineStopsTheProcessGroup() {
    def d as string init fakeDir();
    defer fs.removeAll($d);
    def t as Tesseract init fake($d);
    $t.timeoutMs = 300;
    fs.writeString($d + "/version.sleep", "30");
    def start as time.Time init time.now();
    try {
        version($t);
        missed("the deadline");
    } catch (e) {
        testing.assertEqual($e.kind, "timeout");
        testing.assertTrue(strings.startsWith($e.message, "tesseract: "));
    }
    testing.assertTrue(since($start) < 5000);
    testing.assertTrue(gone($d + "/child.pid"));
}

func testTheDeadlineKillsAChildThatIgnoresTerm() {
    def d as string init fakeDir();
    defer fs.removeAll($d);
    def t as Tesseract init fake($d);
    $t.timeoutMs = 300;
    fs.writeString($d + "/version.sleep", "30");
    fs.writeString($d + "/version.trap", "");
    try {
        version($t);
        missed("the deadline");
    } catch (e) {
        testing.assertEqual($e.kind, "timeout");
    }
    testing.assertTrue(gone($d + "/child.pid"));
}

func testACancelledTaskKillsAChildThatIgnoresTerm() {
    def d as string init fakeDir();
    defer fs.removeAll($d);
    def t as Tesseract init fake($d);
    fs.writeString($d + "/version.sleep", "30");
    fs.writeString($d + "/version.trap", "");
    def run as task of string init spawn {
        version($t);
    };
    for (def i in 0..200) {
        if (fs.exists($d + "/child.pid")) {
            break;
        }
        time.sleep(time.fromMilliseconds(10));
    }
    testing.assertTrue(fs.exists($d + "/child.pid"));
    task.cancel($run);
    def kind as string init "";
    try {
        task.wait($run);
    } catch (e) {
        $kind = $e.kind;
    }
    testing.assertEqual($kind, "cancelled");
    testing.assertTrue(gone($d + "/child.pid"));
}

func testANormalExitKillsWhatTheProgramLeftRunning() {
    def d as string init fakeDir();
    defer fs.removeAll($d);
    def t as Tesseract init fake($d);
    answer($d, "version", recorded(VERSION_V55), "", 0);
    fs.writeString($d + "/version.orphan", "300");
    testing.assertEqual(version($t), "5.5.0");
    testing.assertTrue(gone($d + "/orphan.pid"));
}

func testTheOutputCapIsLimit() {
    def d as string init fakeDir();
    defer fs.removeAll($d);
    def t as Tesseract init fake($d);
    $t.maxOutput = 1000;
    answer($d, "version", strings.replicate("y", 5000), "", 0);
    try {
        version($t);
        missed("the cap");
    } catch (e) {
        testing.assertEqual($e.kind, "limit");
        testing.assertTrue(strings.contains($e.message, "1000-byte cap"));
    }
}

func testTheScratchDirectoryIsRemoved() {
    def d as string init fakeDir();
    defer fs.removeAll($d);
    def saved as string init os.getEnv("TMPDIR");
    def had as bool init os.hasEnv("TMPDIR");
    os.setEnv("TMPDIR", $d + "/tmp");
    fs.mkdir($d + "/tmp");
    def t as Tesseract init fake($d);
    answer($d, "version", recorded(VERSION_V55), "", 0);
    version($t);
    answer($d, "version", "", "no\n", 1);
    try {
        version($t);
    } catch (e) {
        assertTesseract($e, "exit");
    }
    def left as list of string init fs.list($d + "/tmp");
    if ($had) {
        os.setEnv("TMPDIR", $saved);
    } else {
        os.unsetEnv("TMPDIR");
    }
    testing.assertEqual(len($left), 0);
}

func testVersionNumbersCompare() {
    testing.assertTrue(older("4.0.9", "4.1.0"));
    testing.assertTrue(older("5.9.9", "6.0.0"));
    testing.assertFalse(older("4.1.0", "4.1.0"));
    testing.assertFalse(older("10.0.0", "9.9.9"));
    testing.assertEqual(numbers("5.3.0-48-g1a2b"), [5, 3, 0]);
}
