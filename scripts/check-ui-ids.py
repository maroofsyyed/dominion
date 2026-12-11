#!/usr/bin/env python3
"""Fails if any interactive element in App/Dominion lacks an accessibilityIdentifier, or if an
identifier never appears in a UI test. A new button can't ship untested.

Rules:
- Every `Button`, `Toggle`, `Stepper`, `Picker`, `Link`, `Menu`, `.onTapGesture` must carry
  `.accessibilityIdentifier(...)` in its own modifier chain (the lines after its closing bracket
  that start with `.`), or sit inside a helper whose signature takes an `id` parameter and passes it
  to `.accessibilityIdentifier(id)`; calls to such helpers must pass `id:`.
- Every identifier (string literal, or the static prefix of an interpolated one) must appear in a
  file under App/DominionUITests.
Usage: scripts/check-ui-ids.py [repo root]
"""
import pathlib
import re
import sys

ROOT = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else pathlib.Path(__file__).resolve().parent.parent)
APP = ROOT / "App" / "Dominion"
TESTS = ROOT / "App" / "DominionUITests"

INTERACTIVE = re.compile(r"(?<![\w.])(Button|Toggle|Stepper|Picker|Link|Menu)\s*[({]|\.onTapGesture\b")
HELPER_DEF = re.compile(r"func\s+(\w+)\s*\([^)]*\bid:\s*String")
IDENT = re.compile(r'\.accessibilityIdentifier\(\s*("(?:[^"\\]|\\.)*"|[\w.]+)')


def skip_string(text, i):
    """i at an opening quote; returns the index of the closing quote."""
    j = i + 1
    while j < len(text) and text[j] != '"':
        j += 2 if text[j] == "\\" else 1
    return j


def balanced(text, i):
    """i at an opening bracket; returns the index just past its partner."""
    depth = 0
    while i < len(text):
        c = text[i]
        if c == '"':
            i = skip_string(text, i)
        elif c in "({[":
            depth += 1
        elif c in ")}]":
            depth -= 1
            if depth == 0:
                return i + 1
        i += 1
    return i


def statement_end(text, start):
    """Index just past the element's call (arguments and trailing closures such as `label:`),
    then its modifier chain (following lines that start with '.')."""
    m = re.compile(r"[({]").search(text, start)
    i = balanced(text, m.start())
    while True:
        t = re.match(r"[ \t]*(\w+:\s*)?\{", text[i:])
        if not t or (t.group(1) is None and text[i:i + t.end()].count("\n")):
            break
        i = balanced(text, i + t.end() - 1)
    # modifiers on the same line: `Button("Done") { }.accessibilityIdentifier("done")`
    while i < len(text) and text[i] == ".":
        m = re.match(r"\.\w+", text[i:])
        i += m.end()
        if i < len(text) and text[i] in "({":
            i = balanced(text, i)
    while True:
        m = re.match(r"[ \t]*\n(?:[ \t]*//[^\n]*\n)*[ \t]*\.", text[i:])
        if not m:
            break
        k = i + m.end()
        while k < len(text) and text[k] != "\n":
            if text[k] in "({[":
                k = balanced(text, k)
                continue
            if text[k] == '"':
                k = skip_string(text, k)
            k += 1
        i = k
    return i


def enclosing_helper(text, pos, helpers):
    """Name of the helper function whose body contains pos, if it takes an id and applies it."""
    best = None
    for m in HELPER_DEF.finditer(text):
        if m.start() < pos and m.group(1) in helpers:
            best = m
    if not best:
        return None
    # the helper body must still be open at pos
    body_start = text.index("{", best.end())
    depth = 0
    for k in range(body_start, pos):
        if text[k] == "{":
            depth += 1
        elif text[k] == "}":
            depth -= 1
            if depth == 0:
                return None
    return best.group(1)


def static_prefix(literal):
    s = literal.strip('"')
    return s.split("\\(")[0]


def main():
    missing, ids = [], set()
    files = sorted(APP.rglob("*.swift"))
    helpers = set()
    for f in files:
        text = f.read_text()
        for m in HELPER_DEF.finditer(text):
            body = text[m.end():balanced(text, text.index("{", m.end()))]
            if ".accessibilityIdentifier(id)" in body:
                helpers.add(m.group(1))
    for f in files:
        text = f.read_text()
        for m in IDENT.finditer(text):
            if m.group(1).startswith('"'):
                ids.add(static_prefix(m.group(1)))
        for m in INTERACTIVE.finditer(text):
            line_start = text.rfind("\n", 0, m.start()) + 1
            line = text[line_start:text.find("\n", m.start())]
            if line.strip().startswith("//") or "///" in line[: m.start() - line_start]:
                continue
            end = statement_end(text, m.start())
            if ".accessibilityIdentifier(" in text[m.start():end]:
                continue
            if enclosing_helper(text, m.start(), helpers):
                continue
            lineno = text.count("\n", 0, m.start()) + 1
            missing.append(f"{f.relative_to(ROOT)}:{lineno}: {line.strip()[:90]}")
        for name in helpers:
            for m in re.finditer(r"(?<![\w.])%s\(" % name, text):
                if re.match(r"\s*func\s", text[text.rfind("\n", 0, m.start()) + 1:m.start()] + " "):
                    continue
                if text[max(0, m.start() - 5):m.start()].endswith("func "):
                    continue
                call = text[m.start():statement_end(text, m.start())]
                if "id:" not in call:
                    lineno = text.count("\n", 0, m.start()) + 1
                    missing.append(f"{f.relative_to(ROOT)}:{lineno}: {name}(...) call without id:")

    tests = "\n".join(p.read_text() for p in TESTS.rglob("*.swift"))
    untested = sorted(i for i in ids if i and i not in tests)

    ok = True
    if missing:
        ok = False
        print("Interactive elements without an accessibilityIdentifier:")
        print("\n".join("  " + m for m in missing))
    if untested:
        ok = False
        print("Identifiers no UI test mentions:")
        print("\n".join("  " + i for i in untested))
    print(f"{len(ids)} identifiers, {len(missing)} missing, {len(untested)} untested")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
