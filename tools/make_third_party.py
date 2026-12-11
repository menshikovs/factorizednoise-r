"""Generate inst/THIRD_PARTY_NOTICES.md from the vendored Rust crates (development tool, not shipped)."""
import re
import sys
import tomllib
from pathlib import Path

root = Path(__file__).resolve().parent.parent
vendor = root / "src" / "rust" / "vendor"
lock = tomllib.loads((root / "src" / "rust" / "Cargo.lock").read_text(encoding="utf-8"))
sums = {(p["name"], p["version"]): p.get("checksum", "(local path)") for p in lock["package"]}

out = [
    "# Third-party notices",
    "",
    "The R package `factorizednoise` is MIT-licensed (see `LICENSE`). Its compiled code statically links the",
    "Rust crates below, vendored in `src/rust/vendor.tar.xz` and pinned by `src/rust/Cargo.lock`.",
    "Licenses are quoted from each crate's `Cargo.toml`; license texts ship inside the vendored sources.",
    "",
    "| Crate | Version | License | SHA-256 (crates.io) |",
    "|---|---|---|---|",
]
texts = []
for d in sorted(p for p in vendor.iterdir() if p.is_dir()):
    toml = tomllib.loads((d / "Cargo.toml").read_text(encoding="utf-8"))["package"]
    name, ver = toml["name"], toml["version"]
    lic = toml.get("license") or toml.get("license-file") or "see sources"
    out.append(f"| {name} | {ver} | {lic} | {sums.get((name, ver), '?')} |")
    for f in sorted(d.glob("LICENSE*")) + sorted(d.glob("COPYING*")):
        texts.append((name, ver, f.name, f.read_text(encoding="utf-8", errors="replace")))
out += ["", "## License texts", ""]
for name, ver, fname, text in texts:
    out += [f"### {name} {ver} - {fname}", "", "```text", text.rstrip(), "```", ""]
(root / "inst").mkdir(exist_ok=True)
(root / "inst" / "THIRD_PARTY_NOTICES.md").write_text("\n".join(out), encoding="utf-8")
print(f"{len(texts)} license texts, {len(list(vendor.iterdir()))} crates")
