#!/usr/bin/env -S uv run --script
# /// script
# requires-python = ">=3.8"
# dependencies = []
# ///

"""Remove secret-like text entries from the cliphist database."""

import argparse
import re
import subprocess

TOKEN_PATTERNS = [
    re.compile(r"-----BEGIN [A-Z0-9 ]*PRIVATE KEY-----", re.IGNORECASE),
    re.compile(r"\b(?:AKIA|ASIA)[A-Z0-9]{16}\b"),
    re.compile(r"\b(?:gh[pousr]_[A-Za-z0-9_]{20,}|github_pat_[A-Za-z0-9_]{20,})\b"),
    re.compile(r"\bglpat-[A-Za-z0-9_-]{20,}\b"),
    re.compile(r"\bxox[baprs]-[A-Za-z0-9-]{15,}\b"),
    re.compile(r"\bAIza[0-9A-Za-z_-]{35}\b"),
    re.compile(r"\b(?:sk|rk)_(?:live|test)_[A-Za-z0-9]{16,}\b"),
    re.compile(r"\bsk-(?:proj-)?[A-Za-z0-9_-]{20,}\b"),
    re.compile(r"\bmfa\.[A-Za-z0-9_-]{50,}\b"),
    re.compile(r"\beyJ[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}\b"),
    re.compile(r"(?im)^\s*authorization\s*:\s*(?:bearer|basic)\s+\S{12,}"),
    re.compile(r"\b[a-z][a-z0-9+.-]*://[^/\s:@]+:[^/\s@]{4,}@", re.IGNORECASE),
]

ASSIGNMENT_PATTERN = re.compile(
    r"""(?ix)
    (?<![A-Z0-9_.-])
    ["']?[A-Z0-9_.-]*
    (?:password|passwd|passphrase|secret|token|api[_-]?key|access[_-]?token|refresh[_-]?token|client[_-]?secret|private[_-]?key)
    [A-Z0-9_.-]*["']?
    \s*[:=]\s*
    (?:
        "(?P<double>[^"\r\n]{4,})"
        | '(?P<single>[^'\r\n]{4,})'
        | (?P<bare>[^\s,;}"']{4,})
    )
    """
)

PLACEHOLDER_PATTERN = re.compile(
    r"""(?ix)
    (?:
        <[^>\r\n]+>
        | \$[{]?[A-Z_][A-Z0-9_]*[}]?
        | (?:your|enter|insert|replace|set|provide|example|placeholder|redacted)(?:[-_ ]+(?:your|password|passphrase|secret|token|api[-_ ]?key|private[-_ ]?key|value|here|me))*
        | x{4,}
        | [*_-]{4,}
        | (?:null|none|true|false|todo|tbd|n/?a)
    )
    """
)


def looks_secret_like(text):
    if any(pattern.search(text) for pattern in TOKEN_PATTERNS):
        return True

    for match in ASSIGNMENT_PATTERN.finditer(text):
        value = next(value for value in match.groupdict().values() if value is not None).strip()
        if value and not PLACEHOLDER_PATTERN.fullmatch(value):
            return True

    return False


def decode_text(cliphist, entry_id):
    result = subprocess.run(
        [cliphist, "decode"],
        input=f"{entry_id}\t\n".encode("ascii"),
        stdout=subprocess.PIPE,
        stderr=subprocess.DEVNULL,
        check=False,
    )
    if result.returncode != 0:
        return None

    try:
        text = result.stdout.decode("utf-8")
    except UnicodeDecodeError:
        return None

    if any(
        (ord(char) < 32 and char not in "\t\n\r") or 0x7F <= ord(char) <= 0x9F
        for char in text
    ):
        return None

    return text


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--cliphist",
        default="cliphist",
        help="cliphist executable (default: find cliphist on PATH)",
    )
    cliphist = parser.parse_args().cliphist

    listed = subprocess.run(
        [cliphist, "list"],
        stdout=subprocess.PIPE,
        stderr=subprocess.DEVNULL,
        check=False,
    )
    if listed.returncode != 0:
        raise SystemExit("Could not read cliphist history; no entries were changed.")

    matches = []
    for line in listed.stdout.decode("utf-8", errors="replace").splitlines():
        entry_id, separator, preview = line.partition("\t")
        if not separator or not entry_id.isascii() or not entry_id.isdecimal():
            continue
        if preview.startswith("[[ binary data "):
            continue

        text = decode_text(cliphist, entry_id)
        if text is not None and looks_secret_like(text):
            matches.append(entry_id)

    if matches:
        deleted = subprocess.run(
            [cliphist, "delete"],
            input="".join(f"{entry_id}\t\n" for entry_id in matches).encode("ascii"),
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
            check=False,
        )
        if deleted.returncode != 0:
            raise SystemExit("Could not delete matching cliphist entries.")
        print(f"Removed {len(matches)} secret-like clipboard entries.")

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
