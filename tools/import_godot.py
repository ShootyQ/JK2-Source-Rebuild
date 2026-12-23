"""Run Godot's importer without the editor UI. Close Godot first."""
import argparse
from collections import deque
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]
SERIAL = b"[editor]\nimport/use_multiple_threads=false\n"
ANSI = re.compile(r"\x1b\[[0-9;]*m")


def find_editor(path):
    if not path:
        path = shutil.which("godot4") or shutil.which("godot")
    if not path and sys.platform == "win32":
        from tkinter import Tk, filedialog
        window = Tk()
        window.withdraw()
        path = filedialog.askopenfilename(title="Select the Godot 4 editor executable",
                                         filetypes=[("Godot editor", "*.exe")])
        window.destroy()
    if not path or not Path(path).is_file():
        raise SystemExit('Specify the editor path, e.g. python tools\\import_godot.py "C:\\Godot\\Godot.exe"')
    editor = Path(path).resolve()
    console = editor.with_name(editor.stem + "_console.exe")
    return console if sys.platform == "win32" and console.is_file() else editor


def run_import(editor, log):
    command = [str(editor), "--headless", "--path", str(ROOT), "--import", "--verbose"]
    print("Importing with", editor, "\nLog:", log.name, flush=True)
    errors = False
    recent = deque(maxlen=18)
    with subprocess.Popen(command, cwd=ROOT, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                          text=True, encoding="utf-8", errors="replace") as process:
        for line in process.stdout:
            line = ANSI.sub("", line).rstrip()
            print(line, file=log, flush=True)
            recent.append(line)
            if line.startswith(("ERROR:", "SCRIPT ERROR:")):
                errors = True
                print(line)
            elif "reimport |" in line or line.startswith("Godot Engine"):
                print(line, flush=True)
    print("Godot exit code:", process.returncode, file=log)
    if process.returncode or errors:
        print("\n".join(recent))
        print(f"Import failed (exit {process.returncode}). See {log.name}")
        return 1
    print("Import complete. Open project.godot normally.")
    return 0


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("editor", nargs="?", help="Path to your Godot 4 editor")
    editor = find_editor(parser.parse_args().editor)
    override = ROOT / "override.cfg"
    created = False
    try:
        # Never overwrite local overrides or modify the tracked project.godot.
        try:
            with override.open("xb") as out:
                out.write(SERIAL)
                created = True
        except FileExistsError:
            print("Keeping existing override.cfg. Import threading follows your settings.")
        with tempfile.NamedTemporaryFile(mode="w", encoding="utf-8", prefix="JK-import-",
                                         suffix=".log", delete=False) as log:
            return run_import(editor, log)
    finally:
        if created and override.is_file() and override.read_bytes() == SERIAL:
            override.unlink()


if __name__ == "__main__":
    sys.exit(main())
