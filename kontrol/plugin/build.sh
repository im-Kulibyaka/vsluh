#!/bin/sh
# Собирает плагин /controle для загрузки в аккаунт Claude (раздел плагинов «My Uploads»).
# Плагин самодостаточен: SKILL.md + scripts/ctl.py — работает в любом чате, без репозитория vsluh.
set -e
cd "$(dirname "$0")/../.."
cp kontrol/ctl.py .claude/skills/controle/scripts/ctl.py
T=$(mktemp -d)
mkdir -p "$T/controle/.claude-plugin" "$T/controle/skills"
cp -r .claude/skills/controle "$T/controle/skills/controle"
python3 - "$T/controle/.claude-plugin/plugin.json" <<'PY'
import json, sys
json.dump({"name": "controle",
           "description": "Команда /controle КОД: подключиться к телефону с приложением «Контроль», видеть выбранную область экрана в прямом эфире и полностью управлять ею (касания, свайпы, рисование, текст), отвечать в чате поверх экрана."},
          open(sys.argv[1], "w"), ensure_ascii=False)
PY
rm -f kontrol/controle-plugin.zip kontrol/controle-skill.zip
(cd "$T" && zip -qr - controle) > kontrol/controle-plugin.zip
(cd "$T/controle/skills" && zip -qr - controle) > kontrol/controle-skill.zip
rm -rf "$T"
echo "kontrol/controle-plugin.zip, kontrol/controle-skill.zip"
