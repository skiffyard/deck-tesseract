# SPDX-License-Identifier: LGPL-3.0-only
# SPDX-FileCopyrightText: Copyright (C) 2026 mplx <mplx@jennifer-lang.dev>
# pragma-jennifer-version: >=0.31.0

# tesseract - the test fake, kept in src/ because jvc runs the overlays from
# a copy of src/ alone: a stand-in for `tesseract` (POSIX sh, written out by
# `fakeDir`).

/**
 * The stand-in for `tesseract`. It appends its arguments, one per line and
 * then a `----` line, to `$FAKE_TESSERACT_DIR/argv.log`. A call with
 * `--version` is key `version`, one with `--list-langs` key `langs`, any
 * other key `ocr`. For key K it starts, when `K.orphan` exists, a
 * background `sleep` of that many seconds that ignores SIGTERM and is
 * never waited for (pid in `orphan.pid`); it sleeps `K.sleep` seconds when
 * that file exists (with a child `sleep` whose pid goes to `child.pid`,
 * one that ignores SIGTERM when `K.trap` exists), then prints `K.out` and
 * `K.err` and exits with `K.exit` (0 without one). An `ocr` call takes
 * `[--tessdata-dir DIR] IMAGE BASE [options] [configs]`: it copies the
 * image (its standard input for `stdin`) to `image.seen`, and for each
 * config `page.<ext>` to `BASE.<ext>` when that exists (`alto` is `xml`);
 * with `ocr.big` it writes that many bytes to `BASE.txt` and waits.
 */
def const FAKE_TESSERACT as string init '#!/bin/sh
# SPDX-License-Identifier: LGPL-3.0-only
# SPDX-FileCopyrightText: Copyright (C) 2026 mplx <mplx@jennifer-lang.dev>
# A stand-in for tesseract in the tests of @skiffyard/tesseract.
dir="${FAKE_TESSERACT_DIR:?FAKE_TESSERACT_DIR is not set}"
{ for a in "$@"; do printf "%s\n" "$a"; done; printf -- "----\n"; } >>"$dir/argv.log"
pwd >"$dir/cwd.seen"
printf "%s" "$TESSDATA_PREFIX" >"$dir/prefix.seen"
if [ -e "$dir/stray" ]; then head -c "$(cat "$dir/stray")" /dev/zero >stray.tif; fi
key=ocr
for a in "$@"; do
    case "$a" in
        --version) key=version ;;
        --list-langs) key=langs ;;
    esac
done
if [ -e "$dir/$key.orphan" ]; then
    ( trap "" TERM; exec sleep "$(cat "$dir/$key.orphan")" ) &
    echo $! >"$dir/orphan.pid"
fi
if [ -e "$dir/$key.sleep" ]; then
    if [ -e "$dir/$key.trap" ]; then
        ( trap "" TERM; exec sleep "$(cat "$dir/$key.sleep")" ) &
    else
        sleep "$(cat "$dir/$key.sleep")" &
    fi
    echo $! >"$dir/child.pid"
    wait $!
fi
if [ "$key" = ocr ]; then
    if [ "$1" = --tessdata-dir ]; then shift 2; fi
    image="$1"
    base="$2"
    shift 2
    if [ "$image" = stdin ]; then cat >"$dir/image.seen"; else cp "$image" "$dir/image.seen"; fi
    while [ $# -gt 0 ]; do
        case "$1" in
            -l|--psm|--oem|--dpi|-c) shift 2 ;;
            *) break ;;
        esac
    done
    for c in "$@"; do
        ext="$c"
        if [ "$c" = alto ]; then ext=xml; fi
        if [ -e "$dir/page.$ext" ]; then cp "$dir/page.$ext" "$base.$ext"; fi
    done
    if [ -e "$dir/ocr.big" ]; then
        head -c "$(cat "$dir/ocr.big")" /dev/zero >"$base.txt"
        sleep 5
    fi
fi
if [ -e "$dir/$key.out" ]; then cat "$dir/$key.out"; fi
if [ -e "$dir/$key.err" ]; then cat "$dir/$key.err" >&2; fi
if [ -e "$dir/$key.exit" ]; then exit "$(cat "$dir/$key.exit")"; fi
exit 0
';
