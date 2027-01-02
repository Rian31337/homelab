#!/usr/bin/env python3
"""Podstawia sekrety z secrets/vault.yml w miejsce znacznikow __VAULT_<nazwa>__ (w miejscu, w katalogu roboczym).

Uruchamiane przez Jenkinsa przed kopiowaniem plikow na hosty. Nigdy nie commituj wyniku.
"""
import os
import pathlib
import re
import subprocess
import sys

MARK = re.compile(r"__VAULT_([a-z0-9_]+?)__")


def load_vault():
    out = subprocess.run(["ansible-vault", "view", "secrets/vault.yml"], capture_output=True, text=True)
    if out.returncode != 0:
        sys.exit("BLAD: nie moge odszyfrowac secrets/vault.yml (zle albo brakujace haslo Vault)")
    import yaml
    return yaml.safe_load(out.stdout)


def main():
    vault = load_vault()
    files = subprocess.check_output(["git", "-c", f"safe.directory={os.getcwd()}", "ls-files", "-z"], text=True)
    count, missing, results = 0, set(), {}
    for name in filter(None, files.split("\0")):
        path = pathlib.Path(name)
        if path.suffix in (".md", ".py") or not path.is_file():
            continue
        try:
            text = path.read_bytes().decode()
        except UnicodeDecodeError:
            continue
        names = set(MARK.findall(text))
        missing |= {f"{n} ({name})" for n in names if n not in vault}
        if names and not missing:
            results[path] = MARK.sub(lambda m: str(vault[m[1]]), text)
            count += len(names)
    if missing:
        sys.exit("BLAD: brak w secrets/vault.yml: " + ", ".join(sorted(missing)))
    for path, text in results.items():
        path.write_bytes(text.encode())
    print(f"Podstawiono sekrety: {count} w {len(results)} plikach")


if __name__ == "__main__":
    main()
