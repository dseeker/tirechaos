"""QA-only exact export and served-byte provenance, independent of raster metrics."""
import hashlib
import json
from pathlib import Path
import re
from urllib.parse import quote, urljoin
from urllib.request import urlopen

from validate_web_legal_launch_route import check as require

CORE_FILES = ("index.pck", "index.js", "index.wasm", "index.html")
MANIFEST = "build-manifest.json"
HASH = re.compile(r"[0-9a-f]{64}")
CONTACT_REVIEW="--web-material-contact-review"
MATERIAL_FLAGS={
    "stock":[CONTACT_REVIEW],
    "solid":[CONTACT_REVIEW,"--surface-fx-textured","--material-shard-tier"],
    "scope":[CONTACT_REVIEW,"--impact-material-only"],
    "negative":[CONTACT_REVIEW,"--impact-material-only","--no-impact-material-only"],
}


def digest_stream(stream):
    digest = hashlib.sha256()
    size = 0
    for chunk in iter(lambda: stream.read(1024 * 1024), b""):
        digest.update(chunk)
        size += len(chunk)
    return {"bytes": size, "sha256": digest.hexdigest()}


def digest_bytes(data):
    return {"bytes": len(data), "sha256": hashlib.sha256(data).hexdigest()}


def digest_file(path):
    with Path(path).open("rb") as stream:
        return digest_stream(stream)


def _unique_pairs(pairs):
    result = {}
    for key, value in pairs:
        require(key not in result, "duplicate JSON manifest key " + key)
        result[key] = value
    return result


def verify_export(root):
    root = Path(root)
    manifest_path = root / MANIFEST
    require(manifest_path.is_file() and not manifest_path.is_symlink(), "actual build manifest file")
    manifest_bytes = manifest_path.read_bytes()
    manifest = json.loads(manifest_bytes, object_pairs_hook=_unique_pairs)
    require(type(manifest) is dict and set(CORE_FILES) <= set(manifest), "manifest core files")
    require(MANIFEST not in manifest, "manifest must not list itself")
    entries = {p.name: p for p in root.iterdir()}
    require(set(entries) == set(manifest) | {MANIFEST}, "exact full exported file set")
    verified = {}
    for name in sorted(manifest):
        require(bool(name) and name not in (".", "..") and "/" not in name and "\\" not in name
                and Path(name).name == name, "manifest filename")
        record = manifest[name]
        require(type(record) is dict and set(record) == {"bytes", "sha256"}
                and type(record["bytes"]) is int and record["bytes"] >= 0
                and type(record["sha256"]) is str and HASH.fullmatch(record["sha256"]) is not None,
                "manifest file record " + name)
        file = entries[name]
        require(file.is_file() and not file.is_symlink(), "regular exported file " + name)
        actual = digest_file(file)
        require(record == actual, "full exported byte mismatch " + name)
        if name in CORE_FILES:
            require(actual["bytes"] > 0, "empty exported core file " + name)
        verified[name] = actual
    return {"manifest": digest_bytes(manifest_bytes), "files": verified}


def expected_shell(source, flags):
    # Transform only the exact existing launcher structure. Preserve every
    # other byte, including original line endings and the stock HTML.
    raw = (Path(source) / "index.html").read_bytes()
    shell = raw.decode("utf-8")
    require(shell.count("const WORLD_PREVIEW_EXPORT = true;")==1,"actual explicitly exported current world-preview launcher")
    require(list(flags) in list(MATERIAL_FLAGS.values()),"only four exact reviewed material arm flag lists")
    needle = 'const previewArgs = WORLD_PREVIEW_EXPORT\n      ? {args: [...(GODOT_CONFIG.args || []), "--", "--v04-world-preview"]}\n      : {};'
    require(shell.count(needle) == 1, "unexpected launcher: no arbitrary rewriting")
    constants = ", ".join(json.dumps(f) for f in flags)
    replacement = 'const previewArgs = WORLD_PREVIEW_EXPORT\n      ? {args: [...(GODOT_CONFIG.args || []), "--", "--v04-world-preview", ' + constants + ']}\n      : {args: [...(GODOT_CONFIG.args || []), "--", ' + constants + ']};'
    return shell.replace(needle, replacement).encode("utf-8")


def expected_served_files(export, shell):
    # The full manifest itself remains original even though this temporary
    # QA-only launcher has an intentional, independently checked transform.
    files = {name: dict(record) for name, record in export["files"].items()}
    files[MANIFEST] = dict(export["manifest"])
    files["index.html"] = digest_bytes(shell)
    return files


def verify_served_files(base_url, expected):
    require(base_url.endswith("/"), "explicit local arm base URL")
    observed = {}
    for name in sorted(expected):
        url = urljoin(base_url, quote(name, safe=""))
        with urlopen(url, timeout=60) as response:
            require(response.status == 200 and response.geturl() == url, "served URL/status " + name)
            record = digest_stream(response)
            require(response.headers.get("Content-Length") == str(record["bytes"]),
                    "served Content-Length " + name)
        require(record == expected[name], "served app byte mismatch " + name)
        observed[name] = record
    return observed


def verify_transport(transport, expected):
    require(type(transport) is dict and set(transport) == {"served_files", "navigation"},
            "actual HTTP transport fields")
    require(transport["served_files"] == expected, "actual full served export bytes")
    navigation = transport["navigation"]
    require(type(navigation) is dict and set(navigation) == {"status", "exact_url", "method", "body"},
            "actual browser navigation response")
    require(navigation["status"] == 200 and navigation["exact_url"] is True
            and navigation["method"] == "GET" and navigation["body"] == expected["index.html"],
            "actual browser response differs from transformed HTML")
