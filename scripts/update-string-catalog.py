# Regenerates the English entries of Localizable.xcstrings from L10n.string(key, english)
# calls, keeping any existing translations.
import json, re, sys, pathlib
src, out = pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2])
pairs = {}
for f in src.rglob("*.swift"):
    for k, v in re.findall(r'L10n\.string\(\s*"([^"]+)"\s*,\s*"((?:[^"\\]|\\.)*)"\s*\)', f.read_text()):
        pairs[k] = v.encode().decode('unicode_escape')
cat = json.loads(out.read_text()) if out.exists() else {"sourceLanguage": "en", "strings": {}, "version": "1.0"}
for k, v in pairs.items():
    entry = cat["strings"].setdefault(k, {"localizations": {}})
    entry.setdefault("localizations", {})["en"] = {"stringUnit": {"state": "translated", "value": v}}
for k in [k for k in cat["strings"] if k not in pairs]:
    del cat["strings"][k]
out.write_text(json.dumps(cat, ensure_ascii=False, indent=2, sort_keys=True) + "\n")
print(f"{len(pairs)} strings")
