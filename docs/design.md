# Design

## Scope

`@skiffyard/tesseract` runs the Tesseract command line on this machine:
plain text, the TSV rows (words with boxes and confidences), hOCR, ALTO and
searchable PDF from one image, with the language, page segmentation and
engine modes, the resolution and `-c` variables. It reads the version and
the installed language packs.

Not in scope:

- **The C API** (`libtesseract`): Jennifer has no FFI, and the command line
  covers what the deck offers.
- **PDF input.** Tesseract reads images; a scanned PDF's pages are rendered
  first (a `pdftools` deck would do that).
- **Training, box files, `unlv` and `lstmbox` output, orientation and
  script detection (`--psm 0`).**
- **Image lists and several images per run.** One call is one image; a
  multi-page TIFF is one image of several pages.

## Decisions

- **Image bytes go to stdin.** `imageBytes` is passed as the image name
  `stdin` with the bytes in `os.SpawnOptions.input` (M32.34), which keeps
  the deadline and the cap; nothing of the image is written to disk. hOCR
  names such an image `stdin`, as does ALTO from 5.x (4.1.1 leaves its
  `fileName` empty). A caller's file goes to Tesseract as an absolute path,
  not cleaned when it has a `..` part: behind a symbolic link the cleaned path
  is another file than the one whose signature was checked.
- **The image is checked by its signature.** Tesseract (through Leptonica)
  reads a file it does not recognise as an image as a list of image file
  names, one per line, and opens those. Recorded on 4.1.1, 5.3.0 and 5.5.0:
  a text file's first line becomes a file name to read. The deck takes only
  the PNG, JPEG, TIFF, BMP, GIF, PNM, WebP and JPEG 2000 signatures and
  never passes a file named `stdin` or `-` as Tesseract's own word (a
  relative path is made absolute). Tesseract reads bytes on stdin the same
  way, so they get the same check.
- **Outputs are files in the scratch directory.** Tesseract writes
  `<base>.txt`, `.tsv`, `.hocr`, `.xml` (ALTO) and `.pdf` for the configs
  named on the command line, so one run renders every format asked for and
  stdout carries nothing the deck needs. Stdout and stderr go to files
  there too, and the program runs in that directory, so a file it writes
  under a relative name (a debug image) counts against the cap and is removed.
  The caller's relative paths (program, tessdata, image, `TESSDATA_PREFIX`,
  `user_words_file`, `user_patterns_file`) are made absolute first.
- **One run layer.** `execute` spawns the program as a process group leader
  (`os.spawn` with `group: true`) and waits in slices of 1 to 64 ms with
  `os.waitBytesTimeout`, checking the size of every file in the output
  directory between slices. At the deadline, past the cap, or on any error
  (a cancelled task too) the group gets SIGTERM, a second for the leader to
  end, then SIGKILL, always: a member that ignores SIGTERM or outlives the
  leader is killed too. A normal exit also sends the group SIGKILL, so a
  child left in the background does not outlive the call. The stop has no
  loop, and a timed wait throws in a cancelled task, so such a task gets no
  grace period: SIGKILL follows SIGTERM at once.
- **Supported versions 4.1.0 up to 6.0.0.** 4.0 introduced the LSTM engine
  and the `--psm`, `--oem` and `--dpi` spellings; 4.1.0 (July 2019) added the
  ALTO renderer. 5.x (from November 2021) kept the command line and the TSV
  columns; the recordings show integer confidences from 4.1.1 and six
  decimals from 5.3.0 and 5.5.0, and the parser takes both. 6.0.0 is
  excluded until it is tested.
- **Languages checked before the run.** Tesseract with `-l eng+xyz` loads
  `eng`, prints `Failed loading language 'xyz'` and exits 0 (recorded on
  all three versions). The deck compares the requested packs with
  `detect`'s list first, and reads that line on the error output of a run
  as reason `"language"` either way. The list takes any name, since
  Tesseract lists every `*.traineddata` file below the directory; a call may
  ask only for a name made of letters, digits, `_`, `.`, `-` and `/`, without
  a part that starts with a dot, so it stays inside the directory and is
  never read as an option or as a `+` list.
- **Variables strictly.** A `-c` name is a C identifier, a value has no
  control characters, both have length caps; each pair is one argument
  word, so no quoting is involved. Tesseract reports an unknown name
  (`Could not set option`) and exits 0; the deck throws reason `"option"`.
  Variables the deck manages (`tessedit_pageseg_mode`,
  `tessedit_ocr_engine_mode`, the `tessedit_create_*` renderer switches)
  and ones that write files (`debug_file`, `tessedit_write_images`,
  `tessedit_write_params_to_file`, `tessedit_dump_pageseg_images`) are
  refused.
- **Options are a struct with declared defaults**, the optional last
  parameter of every OCR call (`Options{psm: 6}`, or left out), and the
  settings are one too: `Tesseract{}` is `tesseract` on `PATH`, the optional
  parameter of `detect`, `version` and `languages`. `Image` keeps
  `imageFile` and `imageBytes`: a literal would have to name its `bytes`
  field, which cannot declare a default.
- **Zero means Tesseract's default.** `psm`, `dpi` and `engine` (`""`) left
  at their zero value are not passed, so a struct built by hand never asks
  for mode 0 by accident; mode 0 is not offered. `engine` is a word, since
  `--oem 0` is a real choice. `dpi` outside 70 to 2400 is refused: Tesseract
  silently replaces such values.
- **TSV read strictly.** The exact head line, 12 columns, natural numbers
  without leading zeros (at most nine digits), levels 1 to 5, numbers that
  fit the level (page from 1; block, paragraph, line and word from 1 down
  to the row's level, 0 below it), a confidence of -1 or 0 to 100, text
  and confidence only on word rows, a newline after every line.
- **Versions without leading zeros.** `--version` and `Tesseract.version`
  take numbers of at most nine digits without leading zeros, as the
  `--list-langs` count; a first line naming a version in another form (3.x
  printed `3.05.02`) is reason `"version"`. hOCR
  and ALTO are returned unchanged; the PDF is checked for `%PDF`.
- **`detect` once.** `version` and `languages` are kept in the settings; an
  OCR call on settings without them runs `detect` itself, so a forgotten
  `detect` costs two runs but never skips the checks.

## Errors

One struct, `TesseractError` (kind `"tesseract"`, `message`, `reason`,
`exitCode`, `stderr`), for every failure the deck reports itself. Reasons:
`"input"`, `"start"`, `"language"`, `"option"`, `"exit"`, `"data"`,
`"version"`. A file or scratch-directory error the deck meets is one of
them too (`"input"` for an image it cannot read, `"start"` for a scratch
directory it cannot make). A non-zero exit carries the exit code and the error output (or
the standard output when the error output is empty: 4.1 and 5.x print
`Invalid PSM value` there); a language failure Tesseract reports keeps its
exit code. The deadline is kind `"timeout"`, the cap kind `"limit"`; a
`"cancelled"` from the interpreter passes through unchanged.

## Security and limits

| Limit | Value |
|---|---|
| deadline of one run | `DEFAULT_TIMEOUT_MS` (5 min), configurable, `math.MAX_INT` for none |
| each file and stream a run writes | `DEFAULT_MAX_OUTPUT` (64 MiB), at most `MAX_READ` (256 MiB), which `math.MAX_INT` stands for |
| `stderr` kept in an error | 4096 characters |
| `-c` name / value | 128 / 4096 characters |

The program is run without a shell; every word is one argument. Messages
show caller and program text cut to 200 or 300 characters, with control and
bidi characters as `?`. The scratch directory, where Tesseract
writes its outputs, is created by `fs.makeTempDir` and forced to 0700
before the run.
Error output that is not UTF-8 is shown as ISO 8859-1; the outputs asked
for must be UTF-8.

## Testing and validation

`jennifer test src/tesseract_test.j` runs without Tesseract. A fake
`tesseract` (POSIX sh, in `src/topics/fixtures/fake_test.j`) logs every
argument list and replays answers the test writes. The answers are real:
`src/topics/fixtures/records_test.j` holds the output of
`tools/record/record.sh` run in the gate images (Tesseract 5.5.0, 5.3.0,
4.1.1): `--version`, `--list-langs`, the txt, TSV, hOCR and ALTO output and
the error output of the OCR run, a missing pack, a partly missing pack, an
unknown variable and a text file as the image; the PDF and the test image
from 5.5.0. `tools/record/gen.sh` turns a recording into that file. Hand-made
inputs cover what the recordings do not: malformed version, language list
and TSV text, the deadline and a cancelled task (a sleeping fake whose
child ignores SIGTERM, checked dead afterwards), a background child left
by a normal exit, the cap, an unreadable image, image bytes on stdin and
the scratch directory's removal.

`TESSERACT_GATE=1 tools/check-extra.sh` builds the images in `tools/gate`
(Debian trixie, bookworm, bullseye with `tesseract-ocr`, the `eng` and
`deu` packs, ImageMagick and DejaVu fonts), renders a two-line image with
known text inside the container and runs `tools/tesseract-gate.j` with the
local static `jennifer` mounted: detection, text with `eng+deu`, TSV words
and boxes, hOCR, ALTO, PDF, every format from bytes, `--psm 6 --oem 1
--dpi 200 -c`, image bytes on stdin read as the file is, `--tessdata-dir`, a missing pack before and during the run,
an unknown variable, an image list, the deadline and the cap. It skips
without the variable or Docker.

## Known limitations and open questions

- hOCR and ALTO for `imageBytes` name the image `stdin` (4.1.1's ALTO
  leaves it empty).
- Only the eng and deu packs are tested; scripts such as `script/Latin` and
  right-to-left languages are not.
- The 4.x text output ends each page with a form feed, 5.x does not; the
  deck returns either unchanged.
- A Tesseract built without a Leptonica image library (no WebP, say) fails
  that format with exit 1 rather than reason `"input"`.

## Dependencies on the interpreter

Floor `>=0.31.0`, default binary only (capability `exec`; `jennifer-tiny`
has none), for field defaults (M32.12), optional parameters (M32.13) and
`os.spawn` input (M32.34), all 0.31.0. It needs `os.spawn(argv, opts)` with
`group` and `input`, `os.waitBytesTimeout` and `os.signal` to a group whose
leader has exited. Publishing 0.1.0 needs Jennifer 0.31.0 tagged first;
until then CI runs on the `jennifer:dev` image.
