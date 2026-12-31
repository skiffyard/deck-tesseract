# SPDX-License-Identifier: LGPL-3.0-only
# SPDX-FileCopyrightText: Copyright (C) 2026 mplx <mplx@jennifer-lang.dev>
# pragma-jennifer-version: >=0.31.0

# tesseract - core: the program and its settings, the errors, one way to run
# it with a deadline and caps, `version`, `languages` and `detect`. Spliced
# into tesseract.j via include.

/** How long one run may take by default, in milliseconds: five minutes. */
export def const DEFAULT_TIMEOUT_MS as int init 300000;

/** The most one run may write to each output file and stream by default: 64 MiB. */
export def const DEFAULT_MAX_OUTPUT as int init 67108864;

/** The largest output cap, the most the deck reads into memory: 256 MiB. */
export def const MAX_READ as int init 268435456;

/** The oldest supported Tesseract version: ALTO output and the long options are there. */
export def const MIN_VERSION as string init "4.1.0";

/** The first unsupported Tesseract version: a new major may change the CLI and TSV. */
export def const BELOW_VERSION as string init "6.0.0";

# a version number: no leading zeros, at most nine digits
def const NUMBER as string init '(0|[1-9][0-9]{0,8})';

# a version: three numbers, then an optional build suffix (`5.3.0-48-g1a2b`)
def const VERSION as string init NUMBER + '\.' + NUMBER + '\.' + NUMBER +
    '([-.+~][0-9A-Za-z.+~-]*)?';

# what `--version` prints on its first line
def const VERSION_LINE as string init '^tesseract v?(' + VERSION + ')$';

# a first line that names a version this deck does not read: leading zeros
# (3.x printed `tesseract 3.05.02`) or more than nine digits
def const OTHER_VERSION_LINE as string init
    '^tesseract v?([0-9]+\.[0-9]+\.[0-9]+)([-.+~][0-9A-Za-z.+~-]*)?$';

# a version as `Tesseract.version` holds it
def const VERSION_FORMAT as string init '^' + VERSION + '$';

# the first line of `--list-langs`: 4.x without the directory, 5.x with it
def const LANGS_HEAD as string init '^List of available languages( in ".*")? \(' + NUMBER + '\):$';

# a language pack a call may ask for: `eng`, `script/Latin`, `frak2021_1.069`
def const LANGUAGE as string init '^[A-Za-z0-9_][A-Za-z0-9_.-]*(/[A-Za-z0-9_][A-Za-z0-9_.-]*)*$';

# control characters (C0, DEL, C1)
def const CONTROL as string init '[\x00-\x1f\x7f-\x9f]';

# what an error message never shows: control characters and the bidi marks,
# embeddings, overrides and isolates that reorder a terminal line
def const UNSHOWN as string init '[\x00-\x1f\x7f-\x9f\x{200e}\x{200f}' +
    '\x{202a}-\x{202e}\x{2066}-\x{2069}]';

# the most of a stream an error keeps in its `stderr` field
def const MAX_ERROR_TEXT as int init 4096;

# how long a stopped process gets after SIGTERM before SIGKILL
def const STOP_GRACE_MS as int init 1000;

# the longest pause between two looks at a running process, in milliseconds
def const MAX_PAUSE_MS as int init 64;

/**
 * The Tesseract program and how to run it. `Tesseract{}` is `tesseract` on
 * `PATH` with its own language packs, the default deadline and cap; give
 * it to `detect` once and keep the result. Every call checks the fields
 * again, so they may be set directly.
 *
 * @field program {string} the program: a name looked up on `PATH`, or a path holding a `/`;
 *   default `"tesseract"`
 * @field tessdata {string} the directory of the language packs (`--tessdata-dir`), `""` for
 *   Tesseract's own
 * @field timeoutMs {int} the deadline of one run, 0 for `DEFAULT_TIMEOUT_MS`, `math.MAX_INT` for
 *   none
 * @field maxOutput {int} the cap on each file and stream one run writes, 0 for
 *   `DEFAULT_MAX_OUTPUT`, `math.MAX_INT` for the most the deck reads (`MAX_READ`), otherwise at
 *   most `MAX_READ`
 * @field version {string} the version `detect` read, such as `5.5.0`; `""` before
 * @field languages {list of string} the installed language packs `detect` read; empty before
 */
export def struct Tesseract {
    program as string init "tesseract",
    tessdata as string init "",
    timeoutMs as int init 0,
    maxOutput as int init 0,
    version as string init "",
    languages as list of string init []
};

/**
 * A failed call. Every error of kind `"tesseract"` is one, so its fields
 * are safe to read once the kind matches. The deadline is kind
 * `"timeout"`, the output cap kind `"limit"`.
 *
 * @field kind {string} always `"tesseract"`
 * @field message {string} `tesseract: ` and what went wrong
 * @field reason {string} `"input"` (a value refused before anything ran), `"start"` (the program
 *   is missing or cannot start), `"language"` (a language pack is not installed or did not load),
 *   `"option"` (Tesseract did not take a `-c` variable), `"exit"` (a non-zero exit), `"data"`
 *   (output that is not what Tesseract writes) or `"version"` (outside the supported range)
 * @field exitCode {int} the exit code for `"exit"` and `"language"`, 0 otherwise
 * @field stderr {string} the error output (the standard output when that is empty), cut to 4096
 *   characters; `""` if none
 */
export def struct TesseractError {
    kind as string,
    message as string,
    reason as string,
    exitCode as int,
    stderr as string
};

/**
 * Throw a tesseract error without an exit code or output.
 *
 * @param reason {string} the reason, as `TesseractError` lists them
 * @param message {string} what went wrong, without the `tesseract: ` prefix
 * @throws {TesseractError} kind "tesseract", always
 */
func fail(reason as string, message as string) {
    failWith($reason, $message, 0, "");
}

/**
 * Throw a tesseract error.
 *
 * @param reason {string} the reason, as `TesseractError` lists them
 * @param message {string} what went wrong, without the `tesseract: ` prefix
 * @param exitCode {int} the exit code, 0 for none
 * @param stderr {string} the error output, `""` for none
 * @throws {TesseractError} kind "tesseract", always
 */
func failWith(reason as string, message as string, exitCode as int, stderr as string) {
    def kept as string init $stderr;
    if (len($kept) > MAX_ERROR_TEXT) {
        $kept = $kept[..MAX_ERROR_TEXT];
    }
    throw TesseractError{
        kind: "tesseract",
        message: "tesseract: " + $message,
        reason: $reason,
        exitCode: $exitCode,
        stderr: $kept
    };
}

/**
 * Throw the error of output that is not what Tesseract writes.
 *
 * @param why {string} what is wrong with it
 * @throws {TesseractError} kind "tesseract" (reason "data"), always
 */
func malformed(why as string) {
    fail("data", "unexpected output: " + $why);
}

/**
 * The last line of a text that holds more than white space.
 *
 * @param s {string} the text
 * @return {string} the line, trimmed; `""` if there is none
 */
func lastLine(s as string) {
    def last as string init "";
    for (def line in strings.split($s, "\n")) {
        def t as string init strings.trim($line);
        if ($t != "") {
            $last = $t;
        }
    }
    return $last;
}

/**
 * Text quoted for an error message: at most 200 characters, control and
 * bidi characters as `?`.
 *
 * @param s {string} the text
 * @return {string} the text in double quotes
 */
func shown(s as string) {
    return "\"" + cleaned($s, 200) + "\"";
}

/**
 * Text cut to a length, with control and bidi characters as `?`.
 *
 * @param s {string} the text
 * @param most {int} the longest result, before the `...`
 * @return {string} the cleaned text
 */
func cleaned(s as string, most as int) {
    def t as string init $s;
    if (len($t) > $most) {
        $t = $t[..$most] + "...";
    }
    return regex.replace(UNSHOWN, $t, "?");
}

/**
 * A setting or its default when it is 0.
 *
 * @param value {int} the setting
 * @param fallback {int} the default
 * @return {int} the value to use
 */
func orDefault(value as int, fallback as int) {
    if ($value == 0) {
        return $fallback;
    }
    return $value;
}

/**
 * Error output as text for a message. Tesseract writes file names and
 * messages unchecked, so bytes that are not UTF-8 are read as ISO 8859-1
 * here; the output it is asked for is held to UTF-8.
 *
 * @param b {bytes} the bytes
 * @return {string} the text
 */
func errorText(b as bytes) {
    try {
        return encoding.decode("utf-8", $b);
    } catch (e) {
        return encoding.decode("iso-8859-1", $b);
    }
}

/**
 * Output bytes as UTF-8 text.
 *
 * @param b {bytes} the bytes
 * @param what {string} the output, for the message
 * @return {string} the text
 * @throws {TesseractError} kind "tesseract" (reason "data") if they are not UTF-8
 */
func utf8(b as bytes, what as string) {
    try {
        return encoding.decode("utf-8", $b);
    } catch (e) {
        malformed("the " + $what + " is not UTF-8");
    }
}

# --- the program -----------------------------------------------------------

/**
 * Refuse settings whose fields do not hold one of their documented values.
 *
 * @param t {Tesseract} the settings
 * @throws {TesseractError} kind "tesseract" (reason "input") for a refused field
 */
func checkTesseract(t as Tesseract) {
    if ($t.program == "" or regex.matches(CONTROL, $t.program)) {
        fail(
            "input",
            "the program is a name or a path without control characters, got " +
                shown($t.program));
    }
    if ($t.tessdata != "") {
        if (regex.matches(CONTROL, $t.tessdata)) {
            fail(
                "input",
                "the tessdata directory holds a control character: " +
                    shown($t.tessdata));
        }
        if (not fs.isDir($t.tessdata)) {
            fail("input", "the tessdata directory " + shown($t.tessdata) + " is not a directory");
        }
    }
    if ($t.timeoutMs < 0) {
        fail("input", "the deadline is negative");
    }
    if ($t.maxOutput < 0 or ($t.maxOutput > MAX_READ and $t.maxOutput != math.MAX_INT)) {
        fail(
            "input",
            "the output cap is 0 (the default) to " + convert.toString(MAX_READ) +
                ", or math.MAX_INT for " + convert.toString(MAX_READ) + ", got " +
                convert.toString($t.maxOutput));
    }
    if ($t.version != "" and not regex.matches(VERSION_FORMAT, $t.version)) {
        fail("input", "the version is a Tesseract version such as 5.5.0, got " +
            shown($t.version));
    }
    for (def name in $t.languages) {
        if ($name == "" or regex.matches(CONTROL, $name)) {
            fail("input", "an installed language is a pack name, got " + shown($name));
        }
    }
}

/**
 * Refuse a language pack name Tesseract would not read as one, or that
 * leaves the tessdata directory.
 *
 * @param name {string} the name
 * @throws {TesseractError} kind "tesseract" (reason "input") if it is not letters, digits, `_`,
 *   `.` and `-`, in parts between `/` (`script/Latin`) that start with none of `.` and `-`
 */
func checkLanguage(name as string) {
    if (not regex.matches(LANGUAGE, $name)) {
        fail(
            "input",
            "a language is a pack name such as eng, chi_sim or script/Latin, got " +
                shown($name));
    }
}

/**
 * The program to start: a path as given, or a name found on `PATH`.
 *
 * @param name {string} the program
 * @return {string} its path
 * @throws {TesseractError} kind "tesseract" (reason "start") if there is no executable file
 */
func programPath(name as string) {
    if (strings.contains($name, "/")) {
        if (fs.isFile($name) and (fs.stat($name).mode & 0o111) != 0) {
            return $name;
        }
        fail("start", "cannot run " + shown($name) + ": not an executable file");
    }
    for (def dir in strings.split(os.getEnv("PATH"), ":")) {
        if ($dir == "") {
            continue;
        }
        def candidate as string init $dir + "/" + $name;
        if (fs.isFile($candidate) and (fs.stat($candidate).mode & 0o111) != 0) {
            return $candidate;
        }
    }
    fail("start", "cannot run " + shown($name) + ": not found on PATH");
}

/**
 * A path as an absolute one naming the same file, for a program that runs
 * in another directory. A path with a `..` part is not cleaned: after a
 * symbolic link, `..` is the parent of the link's target.
 *
 * @param p {string} the path
 * @return {string} the absolute path
 */
func absolute(p as string) {
    if (path.isAbs($p)) {
        return $p;
    }
    if (lists.contains(strings.split($p, "/"), "..")) {
        return os.cwd() + "/" + $p;
    }
    return path.join(os.cwd(), $p);
}

# --- running it ------------------------------------------------------------

/**
 * A private scratch directory (mode 0700) for one run, with an empty `out`
 * directory for everything the program writes.
 *
 * @return {string} its path; the caller removes it
 * @throws {TesseractError} kind "tesseract" (reason "start") if it cannot be made
 */
func scratch() {
    try {
        def d as string init absolute(fs.makeTempDir("", "jennifer-tesseract-"));
        if ((fs.stat($d).mode & 0o777) != 0o700) {
            fs.chmod($d, 0o700);
        }
        fs.mkdir($d + "/out");
        return $d;
    } catch (e) {
        if ($e.kind == "cancelled") {
            throw $e;
        }
        fail("start", "cannot make a scratch directory: " + cleaned($e.message, 200));
    }
}

/**
 * Milliseconds since a moment.
 *
 * @param since {time.Time} the moment
 * @return {int} the milliseconds
 */
func elapsed(since as time.Time) {
    return time.milliseconds(time.sub(time.now(), $since));
}

/**
 * The output cap of one run: the setting, `DEFAULT_MAX_OUTPUT` for 0,
 * `MAX_READ` for `math.MAX_INT`.
 *
 * @param t {Tesseract} the settings, checked
 * @return {int} the cap in bytes
 */
func outputCap(t as Tesseract) {
    if ($t.maxOutput == math.MAX_INT) {
        return MAX_READ;
    }
    return orDefault($t.maxOutput, DEFAULT_MAX_OUTPUT);
}

/**
 * Run the program in `<dir>/out`, with its streams in `stdout` and `stderr`
 * there, as a process group leader, waiting in growing slices (1 to 64 ms) until it
 * ends, its deadline passes or a file in `<dir>/out` grows past the cap.
 * At the deadline, the cap or any error (a cancelled task too) the group
 * gets SIGTERM and then, after a grace period, SIGKILL; a normal exit
 * sends the group SIGKILL too, so no child the program left behind keeps
 * running.
 *
 * @param t {Tesseract} the settings, checked
 * @param dir {string} the scratch directory
 * @param args {list of string} the arguments after the program
 * @param input {bytes} the program's standard input, empty for none (the null device)
 * @return {os.BytesResult} the exit code and both streams
 * @throws {TesseractError} kind "tesseract" (reason "start") if the program cannot start
 * @throws {Error} kind "timeout" at the deadline, kind "limit" past the cap
 */
func execute(t as Tesseract, dir as string, args as list of string, input as bytes) {
    def program as string init programPath($t.program);
    def argv as list of string init lists.concat([absolute($program)], $args);
    def out as string init $dir + "/out";
    def p as os.Process;
    try {
        $p = os.spawn(
            $argv,
            os.SpawnOptions{
                stdout: $out + "/stdout",
                stderr: $out + "/stderr",
                dir: $out,
                env: childEnv(),
                group: true,
                input: $input
            });
    } catch (e) {
        if ($e.kind == "cancelled") {
            throw $e;
        }
        fail("start", "cannot run " + shown($program) + ": " + cleaned($e.message, 200));
    }
    errdefer halt($p);
    def most as int init outputCap($t);
    def deadline as int init orDefault($t.timeoutMs, DEFAULT_TIMEOUT_MS);
    def started as time.Time init time.now();
    def pause as int init 1;
    def r as os.BytesResult;
    def done as bool init false;
    while (not $done) {
        overCap($out, $most);
        def slice as int init $pause;
        if ($deadline != math.MAX_INT) {
            def left as int init $deadline - elapsed($started);
            if ($left <= 0) {
                throw Error{
                    kind: "timeout",
                    message: "tesseract: no result after " + convert.toString($deadline) +
                        " ms, stopped"
                };
            }
            if ($left < $slice) {
                $slice = $left;
            }
        }
        try {
            $r = os.waitBytesTimeout($p, $slice);
            $done = true;
        } catch (e) {
            if ($e.kind != "timeout") {
                throw $e;
            }
        }
        if ($pause < MAX_PAUSE_MS) {
            $pause = $pause * 2;
        }
    }
    reap($p);
    overCap($out, $most);
    return os.BytesResult{
        exitCode: $r.exitCode,
        stdout: fs.readBytes($out + "/stdout"),
        stderr: fs.readBytes($out + "/stderr"),
        truncated: false
    };
}

/**
 * What the program's environment changes: a relative `TESSDATA_PREFIX`
 * becomes absolute, since the program runs in the scratch directory.
 *
 * @return {map of string to string} the variables to set
 */
func childEnv() {
    def out as map of string to string init {};
    def prefix as bytes init os.getEnvBytes("TESSDATA_PREFIX");
    if (len($prefix) > 0 and $prefix[0] != 0x2F) {
        $out["TESSDATA_PREFIX"] = absolute(os.getEnv("TESSDATA_PREFIX"));
    }
    return $out;
}

/**
 * Throw `"limit"` when a file the program wrote has grown past the cap.
 *
 * @param out {string} the directory it writes to
 * @param most {int} the cap
 * @throws {Error} kind "limit" if one is larger
 */
func overCap(out as string, most as int) {
    for (def name in fs.list($out)) {
        def size as int init fs.stat($out + "/" + $name).size;
        if ($size > $most) {
            throw Error{
                kind: "limit",
                message: "tesseract: " + $name + " passed the " + convert.toString($most) +
                    "-byte cap, stopped"
            };
        }
    }
}

/**
 * Stop a process group that may still run: SIGTERM, up to `STOP_GRACE_MS`
 * for the leader to end, then SIGKILL to the whole group, always (a member
 * may ignore SIGTERM or outlive the leader); reap and release it. It has
 * no loop, so a cancelled task, whose timed waits throw, still
 * reaches SIGKILL; such a task gets no grace period. Never throws, so it
 * can run as an `errdefer` behind any error.
 *
 * @param p {os.Process} the process
 */
func halt(p as os.Process) {
    terminate($p);
    reap($p);
}

/**
 * Send SIGTERM to a process group whose leader still runs and wait up to
 * `STOP_GRACE_MS` for the leader. Never throws: a wait that times out or is
 * cancelled just ends it.
 *
 * @param p {os.Process} the process
 */
func terminate(p as os.Process) {
    try {
        if (not os.poll($p)) {
            os.signal($p, "term");
            os.waitBytesTimeout($p, STOP_GRACE_MS);
        }
    } catch (e) {
        return;
    }
}

/**
 * Send SIGKILL to a process group, which reaches members left after the
 * leader ended, then wait for the leader (not a cancellable wait) and
 * release it. Never throws.
 *
 * @param p {os.Process} the process
 */
func reap(p as os.Process) {
    killGroup($p);
    try {
        os.waitBytes($p);
        os.release($p);
    } catch (e) {
        return;
    }
}

/**
 * Send SIGKILL to a process group. Never throws.
 *
 * @param p {os.Process} the process
 */
func killGroup(p as os.Process) {
    try {
        os.signal($p, "kill");
    } catch (e) {
        return;
    }
}

/**
 * The arguments every run starts with: `--tessdata-dir` when set.
 *
 * @param t {Tesseract} the settings
 * @return {list of string} the arguments
 */
func baseArgs(t as Tesseract) {
    if ($t.tessdata == "") {
        return [];
    }
    return ["--tessdata-dir", absolute($t.tessdata)];
}

/**
 * Run the program with arguments in a scratch directory of its own and
 * return its standard output; a non-zero exit throws.
 *
 * @param t {Tesseract} the settings
 * @param args {list of string} the arguments after the program
 * @return {string} the standard output
 * @throws {TesseractError} kind "tesseract": "input", "start", "exit", "data" (not UTF-8)
 * @throws {Error} kind "timeout" and "limit", as `execute`
 */
func query(t as Tesseract, args as list of string) {
    checkTesseract($t);
    def dir as string init scratch();
    defer fs.removeAll($dir);
    def none as bytes;
    def r as os.BytesResult init execute($t, $dir, lists.concat(baseArgs($t), $args), $none);
    if ($r.exitCode != 0) {
        exited($r);
    }
    return utf8($r.stdout, "standard output");
}

/**
 * Throw the error of a run that exited non-zero: reason `"language"` when
 * Tesseract says a language pack did not load, else `"exit"`. The message
 * ends with the last line of the error output (of the standard output
 * when that is empty: Tesseract prints some refusals there).
 *
 * @param r {os.BytesResult} what the run left
 * @throws {TesseractError} kind "tesseract" (reason "language" or "exit"), always
 */
func exited(r as os.BytesResult) {
    def err as string init errorText($r.stderr);
    if (strings.trim($err) == "") {
        $err = errorText($r.stdout);
    }
    def head as string init "exit " + convert.toString($r.exitCode);
    def why as string init lastLine($err);
    if ($why != "") {
        $head = $head + ": " + cleaned($why, 300);
    }
    def reason as string init "exit";
    if (languageFailed($err)) {
        $reason = "language";
    }
    failWith($reason, $head, $r.exitCode, $err);
}

/**
 * Whether error output says a language pack did not load.
 *
 * @param err {string} the error output
 * @return {bool} whether it holds Tesseract's `Failed loading language` line
 */
func languageFailed(err as string) {
    for (def line in strings.split($err, "\n")) {
        if (strings.startsWith($line, "Failed loading language ")) {
            return true;
        }
    }
    return false;
}

# --- version and languages --------------------------------------------------

/**
 * The numbers of a version.
 *
 * @param v {string} the version, such as `5.5.0` or `5.3.0-48-g1a2b`
 * @return {list of int} major, minor and patch
 */
func numbers(v as string) {
    def m as regex.Match init regex.find('^([0-9]+)\.([0-9]+)\.([0-9]+)', $v);
    return [convert.toInt($m.groups[0]), convert.toInt($m.groups[1]), convert.toInt($m.groups[2])];
}

/**
 * Whether one version comes before another, by major, minor and patch.
 *
 * @param a {string} the one
 * @param b {string} the other
 * @return {bool} whether `a` is older
 */
func older(a as string, b as string) {
    def x as list of int init numbers($a);
    def y as list of int init numbers($b);
    for (def i in 0..3) {
        if ($x[$i] != $y[$i]) {
            return $x[$i] < $y[$i];
        }
    }
    return false;
}

/**
 * Refuse a version outside the supported range.
 *
 * @param v {string} the version
 * @throws {TesseractError} kind "tesseract" (reason "version") if it is older than
 *   `MIN_VERSION` or not older than `BELOW_VERSION`
 */
func checkVersion(v as string) {
    if (older($v, MIN_VERSION) or not older($v, BELOW_VERSION)) {
        fail(
            "version",
            "Tesseract " + cleaned($v, 80) + " is not supported: the deck needs " +
                MIN_VERSION + " or newer, older than " + BELOW_VERSION);
    }
}

/**
 * The version in what `tesseract --version` prints: the first line,
 * `tesseract 5.5.0` (a `v` before the number is allowed, as some builds
 * print it). Its numbers have no leading zeros.
 *
 * @param s {string} its standard output
 * @return {string} the version, such as `5.5.0`
 * @throws {TesseractError} kind "tesseract": reason "version" for numbers with leading zeros or
 *   more than nine digits (3.x printed `3.05.02`), "data" if the first line is no version
 */
func versionOf(s as string) {
    def first as string init strings.split($s, "\n")[0];
    def m as regex.Match init regex.find(VERSION_LINE, $first);
    if ($m.start == -1) {
        def other as regex.Match init regex.find(OTHER_VERSION_LINE, $first);
        if ($other.start != -1) {
            fail(
                "version",
                "Tesseract " + cleaned($other.groups[0], 80) +
                    " is not supported: the deck needs " + MIN_VERSION + " or newer, older than " +
                    BELOW_VERSION);
        }
        malformed("--version starts with " + shown($first) + ", not tesseract and a version");
    }
    return $m.groups[0];
}

/**
 * Run `tesseract --version` and check the version against the supported
 * range, `MIN_VERSION` up to, not including, `BELOW_VERSION`.
 *
 * @param t? {Tesseract} the settings; left out, `Tesseract{}`
 * @return {string} the version, such as `5.5.0`
 * @throws {TesseractError} kind "tesseract": "input" for refused settings, "start" if the program
 *   is missing, "exit" for a non-zero exit, "data" for output that is not a version, "version"
 *   outside the range
 * @throws {Error} kind "timeout" at the deadline, kind "limit" past the cap
 * @example
 *   io.printf("Tesseract %s\n", tesseract.version());
 */
export func version(t? as Tesseract) as string {
    def v as string init versionOf(query($t, ["--version"]));
    checkVersion($v);
    return $v;
}

/**
 * The language packs in what `tesseract --list-langs` prints: a head line
 * with the count, then one name per line: every `*.traineddata` file below
 * the directory, whatever its name.
 *
 * @param s {string} its standard output
 * @return {list of string} the names, in Tesseract's order
 * @throws {TesseractError} kind "tesseract" (reason "data") for a missing head line, a count that
 *   does not match, or a line that is empty or holds a control character
 */
func languagesOf(s as string) {
    if (not strings.endsWith($s, "\n")) {
        malformed("--list-langs does not end with a newline");
    }
    def lines as list of string init strings.split($s[..len($s) - 1], "\n");
    def m as regex.Match init regex.find(LANGS_HEAD, $lines[0]);
    if ($m.start == -1) {
        malformed("--list-langs starts with " + shown($lines[0]));
    }
    def count as int init convert.toInt($m.groups[1]);
    def names as list of string init $lines[1..];
    if (len($names) != $count) {
        malformed("--list-langs announces " + convert.toString($count) + " languages and lists " +
            convert.toString(len($names)));
    }
    for (def name in $names) {
        if ($name == "" or regex.matches(CONTROL, $name)) {
            malformed("--list-langs lists " + shown($name) + ", not a language");
        }
    }
    return $names;
}

/**
 * Run `tesseract --list-langs` (with `--tessdata-dir` when set).
 *
 * @param t? {Tesseract} the settings; left out, `Tesseract{}`
 * @return {list of string} the installed language packs, in Tesseract's order (`osd` among them
 *   when installed)
 * @throws {TesseractError} kind "tesseract": "input", "start", "exit", or "data" for output that
 *   is not the list
 * @throws {Error} kind "timeout" at the deadline, kind "limit" past the cap
 * @example
 *   def installed as list of string init tesseract.languages();
 */
export func languages(t? as Tesseract) as list of string {
    return languagesOf(query($t, ["--list-langs"]));
}

/**
 * Read the version (checked against the supported range) and the
 * installed language packs, and keep them in the settings. Call it once
 * and keep the result: an OCR call on settings without them runs it again.
 *
 * @param t? {Tesseract} the settings; left out, `Tesseract{}` (`tesseract` on `PATH`)
 * @return {Tesseract} the settings with `version` and `languages` filled in
 * @throws {TesseractError} kind "tesseract", as `version` and `languages`
 * @throws {Error} kind "timeout" and "limit", as `version`
 * @example
 *   def t as tesseract.Tesseract init tesseract.detect();
 *   io.printf("Tesseract %s: %s\n", $t.version, strings.join($t.languages, ", "));
 */
export func detect(t? as Tesseract) as Tesseract {
    def out as Tesseract init $t;
    $out.version = version($t);
    $out.languages = languages($t);
    return $out;
}

/**
 * The settings with version and languages known, running `detect` only
 * when one of them is missing.
 *
 * @param t {Tesseract} the settings
 * @return {Tesseract} the settings to use
 * @throws {TesseractError} kind "tesseract", as `detect`
 */
func resolved(t as Tesseract) {
    checkTesseract($t);
    if ($t.version == "" or len($t.languages) == 0) {
        return detect($t);
    }
    checkVersion($t.version);
    return $t;
}
