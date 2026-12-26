<!-- SPDX-License-Identifier: LGPL-3.0-only -->
<!-- SPDX-FileCopyrightText: Copyright (C) 2026 mplx <mplx@jennifer-lang.dev> -->

# tesseract cheatsheet

Every export of `@skiffyard/tesseract`. Guides are listed in
[the introduction](index.md).

```jennifer
import "@skiffyard/tesseract/" as tesseract;
```

A `t` argument is a `Tesseract`, `img` an `Image`, `o` an `Options`; `t?`
and `o?` are optional last parameters (left out: `Tesseract{}`,
`Options{}`). Every
failure is a `TesseractError` (kind `"tesseract"`), except a deadline (kind
`"timeout"`) and the output cap (kind `"limit"`). See [Errors](errors.md).

## Constants

| Constant | Value | Meaning |
|---|---|---|
| `DEFAULT_TIMEOUT_MS` | `300000` | deadline of one run (5 min) |
| `DEFAULT_MAX_OUTPUT` | `67108864` | cap on each file and stream of one run (64 MiB) |
| `MAX_READ` | `268435456` | largest output cap (256 MiB), `math.MAX_INT` stands for it |
| `MIN_VERSION` | `"4.1.0"` | oldest supported Tesseract |
| `BELOW_VERSION` | `"6.0.0"` | first unsupported Tesseract |
| `MIN_DPI` | `70` | lowest `dpi` |
| `MAX_DPI` | `2400` | highest `dpi` |
| `LEVEL_PAGE` | `1` | `Row.level` of a page |
| `LEVEL_BLOCK` | `2` | of a block |
| `LEVEL_PARAGRAPH` | `3` | of a paragraph |
| `LEVEL_LINE` | `4` | of a line |
| `LEVEL_WORD` | `5` | of a word |
| `FORMATS` | `["text", "tsv", "hocr", "alto", "pdf"]` | the formats `recognize` takes |

## The program

| Function | Returns | Does |
|---|---|---|
| `version(t?)` | `string` | `--version`, checked against `MIN_VERSION` to `BELOW_VERSION` |
| `languages(t?)` | `list of string` | `--list-langs`: the installed packs |
| `detect(t?)` | `Tesseract` | `t` with `version` and `languages` filled in |

## Images and options

| Function | Returns | Does |
|---|---|---|
| `imageFile(p)` | `Image` | an image file, read where it is |
| `imageBytes(data)` | `Image` | image bytes, given to Tesseract on its standard input |

## Recognition

| Function | Returns | Does |
|---|---|---|
| `recognize(t, img, formats, o?)` | `Output` | one run, every format asked for |
| `text(t, img, o?)` | `string` | the plain text |
| `tsv(t, img, o?)` | `list of Row` | the TSV rows |
| `hocr(t, img, o?)` | `string` | the hOCR document |
| `alto(t, img, o?)` | `string` | the ALTO document |
| `pdf(t, img, o?)` | `bytes` | the searchable PDF |
| `parseTsv(s)` | `list of Row` | read TSV text strictly |
| `words(rows)` | `list of Row` | the word rows with text |

## Types

### `Tesseract`

Every field has a default, so a literal names only what it changes.

| Field | Meaning |
|---|---|
| `program as string init "tesseract"` | a name on `PATH` or a path with `/` |
| `tessdata as string` | `--tessdata-dir`, `""` for Tesseract's own |
| `timeoutMs as int` | deadline of one run, 0 for the default, `math.MAX_INT` for none |
| `maxOutput as int` | cap on each output file and stream, 0 for the default, `math.MAX_INT` for `MAX_READ` |
| `version as string` | what `detect` read |
| `languages as list of string` | what `detect` read |

### `TesseractError`

| Field | Meaning |
|---|---|
| `kind as string` | always `"tesseract"` |
| `message as string` | `tesseract: ` and what went wrong |
| `reason as string` | `"input"`, `"start"`, `"language"`, `"option"`, `"exit"`, `"data"` or `"version"` |
| `exitCode as int` | the exit code for `"exit"` and `"language"`, else 0 |
| `stderr as string` | the error output (or standard output when that is empty), at most 4096 characters |

### `Options`

Every field has a default (Tesseract's own), so `Options{psm: 6}` names
only what it changes.

| Field | Meaning |
|---|---|
| `languages as list of string` | `-l`, joined with `+`; empty for `eng` |
| `psm as int` | `--psm` 1 to 13, 0 for the default |
| `engine as string` | `--oem`: `"legacy"`, `"lstm"`, `"combined"`, `"default"`, or `""` |
| `dpi as int` | `--dpi` `MIN_DPI` to `MAX_DPI`, 0 for the image's own |
| `variables as map of string to string` | `-c name=value` |

### `Image`

| Field | Meaning |
|---|---|
| `path as string` | the image file, `""` for bytes |
| `data as bytes` | the image bytes, empty for a file |

### `Output`

| Field | Meaning |
|---|---|
| `text as string` | `"text"` |
| `rows as list of Row` | `"tsv"` |
| `hocr as string` | `"hocr"` |
| `alto as string` | `"alto"` |
| `pdf as bytes` | `"pdf"` |

### `Row`

| Field | Meaning |
|---|---|
| `level as int` | `LEVEL_PAGE` to `LEVEL_WORD` |
| `page as int` | page number, from 1 |
| `block as int` | block number in the page |
| `paragraph as int` | paragraph number in the block |
| `line as int` | line number in the paragraph |
| `word as int` | word number in the line |
| `left as int` | box left edge |
| `top as int` | box top edge |
| `width as int` | box width |
| `height as int` | box height |
| `confidence as float` | 0 to 100 on words, -1 elsewhere |
| `text as string` | the word, `""` elsewhere |
