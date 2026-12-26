<!-- SPDX-License-Identifier: LGPL-3.0-only -->
<!-- SPDX-FileCopyrightText: Copyright (C) 2026 mplx <mplx@jennifer-lang.dev> -->

# Errors

| Kind | Thrown as | When |
|---|---|---|
| `"tesseract"` | `tesseract.TesseractError` | the deck's own failures, by `reason` below |
| `"timeout"` | `Error` | a run passed `timeoutMs`; the process group was stopped |
| `"limit"` | `Error` | a file or stream of a run passed `maxOutput`; the process group was stopped |
| `"cancelled"` | `Error` | the task was cancelled; the process group was stopped |

| `reason` | Meaning | `exitCode`, `stderr` |
|---|---|---|
| `"input"` | a value refused before anything ran: a settings field, the image, an option, a format | empty |
| `"start"` | the program is not on `PATH`, not executable, or cannot start | empty |
| `"language"` | a pack is not among the settings' `languages` (before the run), or Tesseract did not load one | the exit code and error output when Tesseract said so |
| `"option"` | Tesseract did not set a `-c` variable (it reports that and exits 0) | the error output |
| `"exit"` | a non-zero exit | set; the last line ends `message` |
| `"data"` | output that is not what Tesseract writes: not UTF-8, no version line, a broken list or TSV, a missing output file, a PDF without `%PDF` | empty |
| `"version"` | the version is outside `MIN_VERSION` to `BELOW_VERSION` | empty |

`stderr` holds the error output, or the standard output when the error
output is empty (Tesseract prints some refusals there), cut to 4096
characters.

```jennifer
try {
    io.printf("%s", tesseract.text($t, tesseract.imageFile("scan.png")));
} catch (e) {
    if ($e.kind == "tesseract") {
        def err as tesseract.TesseractError init $e;
        io.printf("%s (reason %s, exit %d)\n", $err.message, $err.reason, $err.exitCode);
    } elseif ($e.kind == "timeout") {
        io.printf("too slow: %s\n", $e.message);
    } else {
        throw $e;
    }
}
```

Match `kind` and `reason`, never the message. A helper that takes a caught
error is typed `tesseract.TesseractError`, not `Error`, which refuses a
struct.
