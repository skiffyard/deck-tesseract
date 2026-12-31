# Recognition

## Images

| Call | Tesseract reads |
|---|---|
| `imageFile(p)` | the file where it is; a relative path is taken from the current directory |
| `imageBytes(data)` | the bytes, on its standard input (image name `stdin`); nothing is written to disk |

`Image` has no literal form: its `bytes` field cannot declare a default,
so build it with one of the two. The first bytes must be a PNG, JPEG, TIFF, BMP, GIF, PNM, WebP or JPEG 2000
signature, else reason `"input"`. Tesseract reads any other file as a list
of image file names; the deck never hands it one. A PDF is refused too:
render its pages to images first. Multi-page TIFF files are read page by
page.

## Options

`Options` is the optional last parameter of every OCR call; left out, or
`Options{}`, it is Tesseract's defaults. A literal names only what it
changes.

| Field | Passed as | Accepts |
|---|---|---|
| `languages` | `-l eng+deu` | pack names (`eng`, `script/Latin`, `frak2021_1.069`: letters, digits, `_`, `.`, `-` and `/`), each once; empty for `eng` |
| `psm` | `--psm N` | 1 to 13; 0 leaves it out (Tesseract's 3, automatic) |
| `engine` | `--oem N` | `"legacy"` (0), `"lstm"` (1), `"combined"` (2), `"default"` (3); `""` leaves it out |
| `dpi` | `--dpi N` | `MIN_DPI` (70) to `MAX_DPI` (2400); 0 for the image's own |
| `variables` | `-c name=value` | names of letters, digits and `_` (at most 128), values without control characters (at most 4096), in name order |

```jennifer
def o as tesseract.Options init tesseract.Options{
    languages: ["deu"],
    psm: 6,
    engine: "lstm",
    dpi: 300,
    variables: {"preserve_interword_spaces": "1"}
};
```

Refused variables, reason `"input"`:

| Variable | Instead |
|---|---|
| `tessedit_pageseg_mode`, `tessedit_ocr_engine_mode` | `psm`, `engine` |
| `tessedit_create_*` | the formats of `recognize` |
| `debug_file`, `tessedit_write_images`, `tessedit_write_params_to_file`, `tessedit_dump_pageseg_images` | none: they write files of their own |

Tesseract runs in a scratch directory; a relative path in `user_words_file` or
`user_patterns_file` is taken from the program's current directory.

A language must be among the settings' `languages` (reason `"language"`
before the run). A variable Tesseract does not know is reason `"option"`:
Tesseract reports it and carries on, the deck does not.

Page segmentation mode 0 (orientation and script detection only) is not
offered: it produces no text.

## Formats

`recognize(t, img, formats, o?)` runs Tesseract once and renders every
format asked for. The result is an `Output`; formats not asked for stay
empty.

| Format | Field | Content |
|---|---|---|
| `"text"` | `text` | plain text; 4.x ends each page with a form feed (`page_separator`) |
| `"tsv"` | `rows` | the rows read by `parseTsv`, see [Words and boxes](words.md) |
| `"hocr"` | `hocr` | the hOCR XHTML document, unchanged |
| `"alto"` | `alto` | the ALTO XML document, unchanged |
| `"pdf"` | `pdf` | the image with an invisible text layer, as bytes |

hOCR and ALTO name the image file; for `imageBytes` that is `stdin`
(4.1.1's ALTO leaves the name empty).

One call per format:

```jennifer
def img as tesseract.Image init tesseract.imageFile("scan.png");
def o as tesseract.Options init tesseract.Options{languages: ["deu"]};
io.printf("%s", tesseract.text($t, $img, $o));
fs.writeString("scan.hocr", tesseract.hocr($t, $img, $o));
fs.writeString("scan.xml", tesseract.alto($t, $img, $o));
fs.writeBytes("scan.pdf", tesseract.pdf($t, $img, $o));
```

Each of these is a separate run; `recognize` with several formats is one.
