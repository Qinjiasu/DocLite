"""Cross-check the symbol references this project can verify without Xcode.

Covers what breaks most often when files are renamed or strings are added:
  * every member of the helper enums used anywhere is declared;
  * every type declared in `Sources/` is unique;
  * every `.strings` key used in Swift exists in both `en.lproj` and `zh-Hans.lproj`,
    and the two files carry the same key set;
  * dynamic localisation keys (`nameKey:` and titleKey switch returns) are localised too.

Usage:  python3 scripts/symbol_check.py        (exit 0 = clean)
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SOURCES = sorted(ROOT.glob("Sources/**/*.swift"))
RES = ROOT / "Resources"

HELPER_ENUMS = ("Theme", "L10n", "Haptics", "AppLinks", "Invite", "SizeFormat",
                "ExportStore", "CompressionEngine", "SampleDocs", "PDFEngine",
                "SharePosterRenderer", "ImageUtil", "PhotoSaver")

UNTRANSLATED = {"DocLite", "@Qgg1688", "𝕏", "中文", "English", "PRO", "DocLite Pro",
                "DOCLITE PRO", "KB", "·"}


def read(path: Path) -> str:
    return path.read_text(encoding="utf-8")


def main() -> int:
    problems: list[str] = []
    text = {path: read(path) for path in SOURCES}

    # 1. enum member references vs declarations (including `extension <enum>` blocks)
    for name in HELPER_ENUMS:
        declared = set()
        for body in text.values():
            blocks = re.findall(r"(?:enum|extension)\s+%s\b.*?\n\}\n" % name, body, re.S)
            for block in blocks:
                declared |= set(re.findall(r"(?:static\s+)?(?:var|let|func)\s+([A-Za-z_][A-Za-z0-9_]*)", block))
        for path, body in text.items():
            for used in set(re.findall(r"\b%s\.([A-Za-z_][A-Za-z0-9_]*)" % name, body)):
                if used not in declared:
                    problems.append(f"{path.relative_to(ROOT)}: {name}.{used} is not declared")

    # 2. duplicate top-level type declarations
    seen: dict[str, Path] = {}
    for path, body in text.items():
        for name in re.findall(r"^(?:final\s+class|class|actor|struct|enum)\s+([A-Za-z_][A-Za-z0-9_]*)",
                               body, re.M):
            if name in seen and seen[name] != path:
                problems.append(f"type {name} declared twice: {seen[name].relative_to(ROOT)} / {path.relative_to(ROOT)}")
            seen[name] = path

    # 3. localisation keys
    def strings_keys(path: Path) -> set[str]:
        keys = set()
        if not path.exists():
            return keys
        for line in read(path).splitlines():
            match = re.match(r'^"((?:[^"\\]|\\.)*)"\s*=\s*"(?:[^"\\]|\\.)*";\s*$', line)
            if match:
                keys.add(match.group(1))
        return keys

    en = strings_keys(RES / "en.lproj" / "Localizable.strings")
    zh = strings_keys(RES / "zh-Hans.lproj" / "Localizable.strings")
    for missing in sorted(en ^ zh):
        problems.append(f"localisation key only on one side: {missing!r}")

    used_keys = set()
    patterns = [
        re.compile(r'L10n\.t\(\s*"((?:[^"\\]|\\.)*)"'),
        re.compile(r'L10n\.f\(\s*"((?:[^"\\]|\\.)*)"'),
        re.compile(r'String\(localized:\s*"((?:[^"\\]|\\.)*)"'),
        re.compile(r'(?<![A-Za-z0-9_.])(?:Text|Label|Button|TextField|navigationTitle)\(\s*"((?:[^"\\]|\\.)*)"'),
    ]
    for body in text.values():
        for pattern in patterns:
            for match in pattern.finditer(body):
                key = match.group(1)
                if "\\(" in key or key in UNTRANSLATED:
                    continue
                used_keys.add(key)

    # dynamic keys: nameKey: "..." literals and `case ...: return "..."` inside titleKey properties
    for body in text.values():
        for match in re.finditer(r'nameKey:\s*"([^"]+)"', body):
            used_keys.add(match.group(1))
        for block in re.findall(r"var (?:titleKey|shortKey): String \{.*?\n    \}", body, re.S):
            for match in re.finditer(r'return "([^"]+)"', block):
                used_keys.add(match.group(1))
        # PDF sample doc name keys (L10n.t(name) where name is a sample key)
        for match in re.finditer(r'\? "([^"]+\(sample PDF\))" : "([^"]+\(sample PDF\))"', body):
            used_keys.add(match.group(1))
            used_keys.add(match.group(2))

    for key in sorted(used_keys - zh):
        problems.append(f"key used in Swift but not localised: {key!r}")

    if problems:
        print("\n".join(problems))
        print(f"\n{len(problems)} problem(s)")
        return 1
    print(f"OK: {len(text)} swift files, {len(used_keys)} localisation keys, {len(seen)} types")
    return 0


if __name__ == "__main__":
    sys.exit(main())
