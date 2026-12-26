<!-- SPDX-License-Identifier: LGPL-3.0-only -->
<!-- SPDX-FileCopyrightText: Copyright (C) 2026 mplx <mplx@jennifer-lang.dev> -->

# Words and boxes

`tsv(t, img, o?)` (or `recognize` with `"tsv"`) reads Tesseract's TSV output
into `Row` values: one per page, block, paragraph, line and word, in order.
`words(rows)` keeps the word rows that hold text.

```jennifer
def rows as list of tesseract.Row init tesseract.tsv($t, tesseract.imageFile("scan.png"));
for (def w in tesseract.words($rows)) {
    io.printf("%s %f|prec=1 at %d,%d (%dx%d)\n", $w.text, $w.confidence, $w.left, $w.top,
        $w.width, $w.height);
}
```

| Field | Column | Meaning |
|---|---|---|
| `level` | `level` | `LEVEL_PAGE` (1), `LEVEL_BLOCK` (2), `LEVEL_PARAGRAPH` (3), `LEVEL_LINE` (4), `LEVEL_WORD` (5) |
| `page` | `page_num` | from 1 |
| `block` | `block_num` | in the page; 0 on a page row |
| `paragraph` | `par_num` | in the block; 0 above paragraph rows |
| `line` | `line_num` | in the paragraph; 0 above line rows |
| `word` | `word_num` | in the line; 0 above word rows |
| `left`, `top`, `width`, `height` | same | the box in pixels |
| `confidence` | `conf` | 0 to 100 on word rows (an integer in 4.x, six decimals in 5.x); -1 elsewhere |
| `text` | `text` | the word; `""` elsewhere |

## Reading TSV text

`parseTsv(s)` reads TSV text from elsewhere, such as a file Tesseract
wrote. It is strict; reason `"data"` for:

| Refused | Example |
|---|---|
| a first line other than Tesseract's head line | `level page ...` |
| a missing final newline, an empty line | |
| a row with other than 12 columns | |
| a number that is not a natural number, or with a leading zero | `-30`, `01` |
| a level outside 1 to 5 | `0`, `6` |
| a confidence outside -1 and 0 to 100 | `101`, `100.5`, `-2` |
| a row above word level with text or a confidence | `4 ... 90 line` |
| a control character in the text | |
