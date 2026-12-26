<!-- SPDX-License-Identifier: LGPL-3.0-only -->
<!-- SPDX-FileCopyrightText: Copyright (C) 2026 mplx <mplx@jennifer-lang.dev> -->

# The program

A `Tesseract` holds the program and how to run it. Every field has a
declared default, so `Tesseract{}` is `tesseract` on `PATH` and a literal
names only what it changes; `detect` fills in the version and the
installed language packs.

```jennifer
def t as tesseract.Tesseract init tesseract.detect();
io.printf("Tesseract %s, packs: %s\n", $t.version, strings.join($t.languages, " "));
```

| Field | Default | Meaning |
|---|---|---|
| `program` | `"tesseract"` | a name looked up on `PATH`, or a path holding a `/` |
| `tessdata` | `""` | the pack directory, passed as `--tessdata-dir`; `""` for Tesseract's own |
| `timeoutMs` | 0 | deadline of one run; 0 for `DEFAULT_TIMEOUT_MS` (5 min), `math.MAX_INT` for none |
| `maxOutput` | 0 | cap on each file and stream one run writes; 0 for `DEFAULT_MAX_OUTPUT` (64 MiB), `math.MAX_INT` for `MAX_READ` (256 MiB), at most `MAX_READ` |
| `version` | `""` | filled by `detect` |
| `languages` | `[]` | filled by `detect` |

Every call checks the fields again, so they may also be set directly:

```jennifer
def t as tesseract.Tesseract init tesseract.detect(tesseract.Tesseract{
    program: "/opt/tesseract/bin/tesseract",
    tessdata: "/opt/tessdata_best",
    timeoutMs: 60000
});
```

## Detection

| Call | Runs | Returns |
|---|---|---|
| `version(t?)` | `tesseract --version` | the version on the first line, checked against the range |
| `languages(t?)` | `tesseract --list-langs` | the installed packs, in Tesseract's order (`osd` among them when installed) |
| `detect(t?)` | both | `t` with `version` and `languages` filled in |

Left out, `t` is `Tesseract{}`.

Call `detect` once and keep the result. An OCR call on settings whose
`version` or `languages` is empty runs `detect` first, two extra runs each
time.

## Supported versions

`MIN_VERSION` (`4.1.0`) up to, not including, `BELOW_VERSION` (`6.0.0`).
A version outside, or one whose numbers have leading zeros (3.x printed
`3.05.02`), is reason `"version"`, from `version`, `detect`, or an OCR call
on settings whose `version` was set by hand.

| Version | Why the bound |
|---|---|
| 4.1.0 | the first with the `alto` renderer |
| 6.0.0 | a new major may change the command line or the TSV columns |

## Deadline and cap

The program runs as a process group leader with its output in a private
scratch directory. Past the deadline (kind `"timeout"`), when any file it
writes grows past `maxOutput` (kind `"limit"`), or when the task running
the call is cancelled, the group gets SIGTERM, then SIGKILL one second
later (at once in a cancelled task), so a child that ignores SIGTERM is
stopped too. After a normal exit the group gets SIGKILL as well: nothing
the program left in the background keeps running. The scratch directory
is removed after every call.
