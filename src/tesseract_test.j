# SPDX-License-Identifier: LGPL-3.0-only
# SPDX-FileCopyrightText: Copyright (C) 2026 mplx <mplx@jennifer-lang.dev>
# pragma-jennifer-version: >=0.31.0

/**
 * White-box tests: jennifer test src/tesseract_test.j (from the deck root)
 *
 * No test needs Tesseract. A fake `tesseract` (POSIX sh) logs each argument
 * list and replays output recorded from the real program (5.5.0, 5.3.0 and
 * 4.1.1 in the gate images). The fake and the recordings live in
 * `topics/fixtures/`, inside src/, because jvc runs the overlays from a
 * copy of src/ alone. The topic overlays are fragments spliced in here,
 * not standalone suites.
 */
use task;
use testing;

include "topics/core_test.j";
include "topics/options_test.j";
include "topics/tsv_test.j";
include "topics/ocr_test.j";
