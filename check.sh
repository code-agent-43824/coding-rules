#!/usr/bin/env bash
# Механические проверки свода. §2 требует, чтобы проверяемый машинно факт сторожил
# тест, а не дисциплина, — это он и есть.
#
#   ./check.sh

set -uo pipefail

repo=$(cd "$(dirname "$0")" && pwd)
cd "$repo"

MAX_LINES=200

fail=0
ok()   { printf '  ok   %s\n' "$1"; }
bad()  { printf '  FAIL %s\n' "$1"; fail=1; }
skip() { printf '  skip %s\n' "$1"; }

echo "1. Размер свода"
lines=$(wc -l < AGENTS.md)
if [ "$lines" -le "$MAX_LINES" ]; then ok "AGENTS.md: $lines строк (потолок $MAX_LINES)"
else bad "AGENTS.md: $lines строк, потолок $MAX_LINES"; fi

echo "2. Перекрёстные ссылки внутри свода"
for ref in $(grep -o '§[0-9]\+' AGENTS.md | sort -u); do
  n=${ref#§}
  if grep -q "^## $n\. " AGENTS.md; then ok "$ref"; else bad "$ref — раздела нет"; fi
done

echo "3. Markdown-ссылки указывают на существующие файлы"
# Проверяются только настоящие ссылки [текст](путь). Упоминания в обратных кавычках —
# это проза, она называет файлы других проектов и существовать здесь не обязана.
# AGENTS.md исключён по §0: он копируется как есть и называет файлы, которых тут нет.
links=0
broken=0
for f in *.md; do
  [ "$f" = AGENTS.md ] && continue
  while read -r target; do
    [ -z "$target" ] && continue
    case "$target" in http*|\#*) continue;; esac
    links=$((links+1))
    if [ ! -e "${target%%#*}" ]; then bad "$f -> $target"; broken=$((broken+1)); fi
  done < <(grep -oE '\]\([^)]+\)' "$f" | sed 's/^](//; s/)$//')
done
[ "$broken" -eq 0 ] && ok "проверено ссылок: $links"

echo "4. install.sh"
if bash -n install.sh 2>/dev/null; then ok "синтаксис"; else bad "синтаксис"; fi

origin=$(git remote get-url origin 2>/dev/null)
if [[ $origin =~ (^|[/:@])github\.com[:/]([^/]+/[^/]+)/?$ ]]; then
  slug=${BASH_REMATCH[2]%.git}
  if grep '^RAW_URL=' install.sh | grep -Fq "https://raw.githubusercontent.com/$slug/"; then
    ok "url ведёт на $slug"
  else
    bad "url в install.sh не на $slug"
  fi
else
  skip "нет origin на GitHub — url не сверить"
fi

tmp=$(mktemp -d)
if git init -q "$tmp" 2>/dev/null && (cd "$tmp" && bash "$repo/install.sh" >/dev/null 2>&1); then
  if [ -s "$tmp/AGENTS.md" ] && [ "$(head -1 "$tmp/CLAUDE.md")" = '@AGENTS.md' ]; then
    ok "прогон в чистом репозитории"
  else
    bad "прогон в чистом репозитории: файлы не на месте"
  fi
else
  skip "прогон в чистом репозитории (нет сети или git)"
fi
rm -rf "$tmp"

echo
[ "$fail" -eq 0 ] && echo "Всё зелено." || echo "Есть провалы."
exit "$fail"
