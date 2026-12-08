#!/usr/bin/env bash
set -euo pipefail

# Promotes validated code from preview/ -> src/ ONLY after Evaluator >= 9.0 approval.
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PREVIEW_DIR="$ROOT_DIR/preview"
SRC_DIR="$ROOT_DIR/src"

if [[ "${1:-}" != "--approved" ]]; then
  echo "ERRO: Promoção bloqueada. Exige aprovação do Avaliador (>= 9.0) registrada em docs/avaliacao.md."
  echo "Uso: ./tools/promote_preview.sh --approved"
  exit 1
fi

SUBDIRS=(autoload core world entities combat ui)
FOUND_ANY=0
for sub in "${SUBDIRS[@]}"; do
  if [[ -d "$PREVIEW_DIR/$sub" ]]; then
    FOUND_ANY=1
  fi
done

if [[ "$FOUND_ANY" -eq 0 ]]; then
  echo "ERRO: Nenhum diretório de código encontrado em preview/ para promover."
  exit 1
fi

mkdir -p "$SRC_DIR"

for sub in "${SUBDIRS[@]}"; do
  if [[ -d "$PREVIEW_DIR/$sub" ]]; then
    rm -rf "$SRC_DIR/$sub"
    mv "$PREVIEW_DIR/$sub" "$SRC_DIR/$sub"
  fi
done

# Rewrite res://preview/ references to res://src/ inside promoted files and project.godot
python3 - "$SRC_DIR" "$ROOT_DIR/project.godot" "$ROOT_DIR/export_presets.cfg" <<'PY'
import pathlib, sys

src_dir = pathlib.Path(sys.argv[1])
project_godot = pathlib.Path(sys.argv[2])
export_presets = pathlib.Path(sys.argv[3])

for path in src_dir.rglob("*"):
    if path.is_file() and path.suffix in {".gd", ".tscn", ".tres"}:
        txt = path.read_text(encoding="utf-8")
        if "res://preview/" in txt:
            path.write_text(txt.replace("res://preview/", "res://src/"), encoding="utf-8")

for cfg in (project_godot,):
    if cfg.exists():
        txt = cfg.read_text(encoding="utf-8")
        cfg.write_text(txt.replace("res://preview/", "res://src/"), encoding="utf-8")

if export_presets.exists():
    import re
    txt = export_presets.read_text(encoding="utf-8")
    txt = re.sub(r'exclude_filter="[^"]*"', 'exclude_filter="preview/*, tools/*, docs/*"', txt, count=1)
    export_presets.write_text(txt, encoding="utf-8")
PY

# Remove stale .godot cache so Godot rebuilds class_name/UID cache cleanly
rm -rf "$ROOT_DIR/.godot"

echo "Promoção concluída com sucesso: preview/ -> src/ (referências atualizadas e preview/ limpo)."
