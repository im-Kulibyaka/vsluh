#!/bin/sh
# Собирает плагин /controle:
#  - plugins/controle/ — плагин для маркетплейса GitHub (.claude-plugin/marketplace.json в корне репозитория);
#  - kontrol/controle-plugin.zip — тот же плагин архивом для ручной загрузки («My Uploads»).
# Источник: .claude/skills/controle и kontrol/ctl.py.
set -e
cd "$(dirname "$0")/../.."
cp kontrol/ctl.py .claude/skills/controle/scripts/ctl.py
P=plugins/controle
rm -rf "$P/skills"; mkdir -p "$P/.claude-plugin" "$P/skills"
cp -r .claude/skills/controle "$P/skills/controle"
python3 - "$P/.claude-plugin/plugin.json" <<'PY'
import json, sys
json.dump({"name": "controle", "version": "3.1.0",
           "description": "Команда /controle КОД: подключиться к телефону с приложением «Контроль», видеть выбранную область экрана в прямом эфире и полностью управлять ею (касания, свайпы, рисование, текст), отвечать в чате поверх экрана.",
           "author": {"name": "im-kulibyaka"},
           "homepage": "https://im-kulibyaka.github.io/vsluh/kontrol/",
           "repository": "https://github.com/im-kulibyaka/vsluh"},
          open(sys.argv[1], "w"), ensure_ascii=False, indent=2)
PY
rm -f kontrol/controle-plugin.zip
(cd plugins && zip -qr - controle) > kontrol/controle-plugin.zip
