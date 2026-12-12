#!/usr/bin/env bash
# Кладёт свод правил в текущий репозиторий: скачивает AGENTS.md и подключает его
# импортом из CLAUDE.md. Идемпотентен — можно запускать повторно для обновления.
#
# AGENTS.md перезаписывается ЦЕЛИКОМ. Это безопасно ровно потому, что проектное
# в него не кладут: команды, неочевидное и отступления проект держит в CLAUDE.md
# (§0 и «Приложение» свода). CLAUDE.md скрипт не трогает, кроме строки импорта.
#
#   curl -fsSL https://raw.githubusercontent.com/code-agent-43824/coding-rules/main/install.sh | bash

set -euo pipefail

RAW_URL="https://raw.githubusercontent.com/code-agent-43824/coding-rules/main/AGENTS.md"
IMPORT_LINE='@AGENTS.md'

if [ ! -d .git ]; then
  echo "Ошибка: $(pwd) — не корень git-репозитория." >&2
  exit 1
fi

curl -fsSL "$RAW_URL" -o AGENTS.md
echo "AGENTS.md   — перезаписан целиком, $(wc -l < AGENTS.md) строк"

if [ ! -f CLAUDE.md ]; then
  printf '%s\n' "$IMPORT_LINE" > CLAUDE.md
  echo "CLAUDE.md   — создан с импортом"
elif grep -qxF "$IMPORT_LINE" CLAUDE.md; then
  echo "CLAUDE.md   — импорт уже на месте"
else
  printf '%s\n\n' "$IMPORT_LINE" | cat - CLAUDE.md > CLAUDE.md.tmp
  mv CLAUDE.md.tmp CLAUDE.md
  echo "CLAUDE.md   — импорт добавлен первой строкой"
fi

# Ствол — ветка, в которую по §1 свода идут все коммиты: origin/HEAD, иначе
# origin/main или origin/master, иначе (репозиторий без remote) текущая ветка.
trunk=$(git symbolic-ref --quiet --short refs/remotes/origin/HEAD 2>/dev/null || true)
trunk=${trunk#origin/}
if [ -z "$trunk" ]; then
  for b in main master; do
    if git show-ref --quiet --verify "refs/remotes/origin/$b"; then trunk=$b; break; fi
  done
fi
[ -n "$trunk" ] || trunk=$(git symbolic-ref --quiet --short HEAD 2>/dev/null || echo main)
current=$(git symbolic-ref --quiet --short HEAD 2>/dev/null || true)

echo
echo "Осталось закоммитить прямо в ствол $trunk — без вопросов владельцу (§1 и §6 свода):"
if [ -n "$current" ] && [ "$current" != "$trunk" ]; then
  echo "  git switch $trunk      # сейчас ветка $current; ветку сессии не пушить"
fi
echo "  git add AGENTS.md CLAUDE.md && git commit -m 'chore: update agent rules' && git push origin $trunk"
echo "Если CLAUDE.md проекта называет маркер пропуска деплоя, добавьте его в сообщение коммита."
