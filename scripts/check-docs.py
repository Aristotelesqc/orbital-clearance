"""Check tracked Markdown links from the repository root."""

from pathlib import Path
import posixpath
import re
import subprocess
from urllib.parse import unquote, urlsplit


REQUIRED = {
    "AGENTS.md",
    "README.md",
    "CONTRIBUTING.md",
    "SECURITY.md",
    "LICENSE",
    "docs/adr/README.md",
    "docs/adr/DECISIONS.md",
    ".github/pull_request_template.md",
}
LINK = re.compile(r"\[[^\]\n]*\]\(([^)\n]+)\)")


def check_links(source: str, tracked: set[str]) -> list[str]:
    errors = []
    in_fence = False
    for number, line in enumerate(Path(source).read_text(encoding="utf-8").splitlines(), 1):
        if line.lstrip().startswith(("```", "~~~")):
            in_fence = not in_fence
            continue
        if in_fence:
            continue
        for match in LINK.finditer(line):
            target = match.group(1).strip()
            url = urlsplit(target)
            if url.scheme or url.netloc or not url.path:
                continue
            relative = posixpath.join(posixpath.dirname(source), unquote(url.path))
            if posixpath.normpath(relative) not in tracked:
                errors.append(f"{source}:{number}: missing target {target}")
    return errors


def main() -> int:
    paths = subprocess.check_output(["git", "ls-files", "-z"]).decode("utf-8")
    tracked = {path for path in paths.split("\0") if path and Path(path).is_file()}
    errors = [f"Missing required file: {name}" for name in sorted(REQUIRED - tracked)]
    documents = sorted(name for name in tracked if name.endswith(".md"))
    for source in documents:
        errors.extend(check_links(source, tracked))
    if errors:
        print("\n".join(errors))
        return 1
    print(f"Checked {len(documents)} Markdown files.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
