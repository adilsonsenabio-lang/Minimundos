"""Stage the private Android test project from committed sources."""
import argparse
import io
import json
from pathlib import Path
import subprocess
import zipfile

ROOT = Path(__file__).resolve().parents[2]
BASE = "a6743ac61a07918456faa19de7632a2da4fa97c0"
PRESET = "Android teste privado"


def git(*args):
    return subprocess.check_output(["git", *args], cwd=ROOT)


def prepare(destination):
    source = git("rev-parse", "HEAD").decode().strip()
    git("merge-base", "--is-ancestor", BASE, source)
    if git("diff", "--name-only", BASE, source, "--", "game"):
        raise SystemExit("game/ diverge da base aprovada do PR #11.")
    if destination.is_relative_to(ROOT):
        raise SystemExit("Use uma pasta de saída fora do repositório.")
    destination.mkdir(parents=True, exist_ok=False)
    archive = git("archive", "--format=zip", source, "game", "tools/android-test")
    with zipfile.ZipFile(io.BytesIO(archive)) as files:
        for entry in files.infolist():
            if entry.is_dir():
                continue
            path = Path(entry.filename)
            if path.parts[0] == "game":
                target = destination.joinpath(*path.parts[1:])
            elif path.name in {"owner_panel.gd", "owner_report.gd", "owner_report_test.gd",
                                "export_presets.cfg"}:
                target = destination / path.name
            else:
                continue
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_bytes(files.read(entry))

    project = destination / "project.godot"
    settings = project.read_text(encoding="utf-8")
    settings = settings.replace('config/name="MiniMundos"', 'config/name="MiniMundos Teste Android"')
    settings = settings.replace("[display]", '[autoload]\n\nOwnerTest="*res://owner_panel.gd"\n\n[display]')
    settings = settings.replace("[display]\n", "[display]\n\nwindow/handheld/orientation=6\n")
    project.write_text(settings, encoding="utf-8")
    metadata = {"base_sha": BASE, "revision_sha": source, "build": "0.1.0-test (1)"}
    (destination / "owner_build.json").write_text(json.dumps(metadata), encoding="utf-8")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("destination", type=Path, help="Nova pasta fora do repositório")
    args = parser.parse_args()
    prepare(args.destination.resolve())
    print(f"Projeto privado preparado em {args.destination}")


if __name__ == "__main__":
    main()
