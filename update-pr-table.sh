#!/bin/bash
# Генерирует таблицу PR пользователя Golopmoui3 для README профиля (открытые и смёрженные в upstream).
# Заполняет блок между маркерами <!-- PR-TABLE:START --> и <!-- PR-TABLE:END -->.
set -euo pipefail

OWNER="Golopmoui3"
README="${1:-README.md}"
ICON_BASE="https://raw.githubusercontent.com/${OWNER}/${OWNER}/main/assets/icons"

# Открытые PR (в ревью)
open_prs=$(gh api "search/issues?q=type:pr+author:${OWNER}+is:open&per_page=50&sort=updated&order=desc" \
  --jq '.items[]
    | select(.pull_request != null)
    | [.number, .repository_url, .title, .html_url]
    | @tsv' 2>/dev/null || true)

# Вручную заленженные в upstream PR (GitHub закрывает их без флага merged)
read -r -d '' extra_merged_prs <<'EOF' || true
4292	https://api.github.com/repos/TelegramMessenger/telegram-macos	Use LoomDocumentEvaluator for stateless Loom document evaluation (#3885, landed in beta)	https://github.com/TelegramMessenger/telegram-macos/pull/4292
4272	https://api.github.com/repos/TelegramMessenger/telegram-macos	InstantPageRendering, ChatUI, FeatureScreensUI: share placeholder webpage helper (#3885, landed in beta `59e3d80bb6`)	https://github.com/TelegramMessenger/telegram-macos/pull/4272
EOF

# Смёрженные PR в upstream (исключая собственные репозитории)
merged_prs_api=$(gh api "search/issues?q=type:pr+author:${OWNER}+is:merged+-user:${OWNER}&per_page=50&sort=updated&order=desc" \
  --jq '.items[]
    | select(.pull_request != null)
    | [.number, .repository_url, .title, .html_url]
    | @tsv' 2>/dev/null || true)

merged_prs=$(printf '%s\n%s\n' "$extra_merged_prs" "$merged_prs_api" | awk -F'\t' 'NF>=4 && !seen[$4]++')

table=""

# Секция открытых PR
table+="### <img src=\"${ICON_BASE}/rocket.png\" width=\"22\" height=\"22\" valign=\"middle\"/> На рассмотрении в Upstream (Open PRs)"$'\n\n'
if [ -n "$open_prs" ]; then
  table+="| PR | Что чинит |"$'\n'"|---|---|"
  while IFS=$'\t' read -r number repo_url title html_url; do
    repo="${repo_url#https://api.github.com/repos/}"
    esc_title=$(printf '%s' "$title" | sed 's/|/\\|/g')
    table+=$'\n'"| <img src=\"${ICON_BASE}/rocket.png\" width=\"18\" height=\"18\" valign=\"middle\"/> [${repo}#${number}](${html_url}) | ${esc_title} |"
  done <<< "$open_prs"
else
  table+="_Открытых PR сейчас нет — всё смёржено или в разработке._"
fi

# Секция смёрженных PR
table+=$'\n\n'"### <img src=\"${ICON_BASE}/check.png\" width=\"22\" height=\"22\" valign=\"middle\"/> Принятые в Upstream (Merged PRs)"$'\n\n'
if [ -n "$merged_prs" ]; then
  table+="| PR | Репозиторий / Что сделано |"$'\n'"|---|---|"
  while IFS=$'\t' read -r number repo_url title html_url; do
    repo="${repo_url#https://api.github.com/repos/}"
    esc_title=$(printf '%s' "$title" | sed 's/|/\\|/g')
    table+=$'\n'"| <img src=\"${ICON_BASE}/check.png\" width=\"18\" height=\"18\" valign=\"middle\"/> [${repo}#${number}](${html_url}) | ${esc_title} |"
  done <<< "$merged_prs"
else
  table+="_Пока нет смёрженных PR._"
fi

# Собираем новый README: всё до START, новый блок, всё после END.
table_file=$(mktemp)
printf "%s\n" "$table" > "$table_file"

tmp=$(mktemp)
awk -v start='<!-- PR-TABLE:START -->' -v end='<!-- PR-TABLE:END -->' -v table_file="$table_file" '
  {
    line = $0
    sub(/\r$/, "", line)
  }
  line == start {
    print start
    print ""
    while ((getline t < table_file) > 0) print t
    print ""
    inblock=1
    next
  }
  line == end   { inblock=0; print end; next }
  !inblock      { print $0 }
' "$README" > "$tmp"

rm -f "$table_file"
mv "$tmp" "$README"
echo "PR table updated successfully."
