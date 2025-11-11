#!/usr/bin/env bash
set -euo pipefail

_usage() {
  cat <<EOF
Использование: $(basename "$0") --name NAME [--user|--system] [--yes] [--dry-run]

Опции:
  --name NAME    Имя приложения (без расширения). Обязательное.
  --user         Удалять пользовательские файлы (по умолчанию).
  --system       Удалять системные файлы (требует sudo для /usr/share или /usr/local).
  --yes          Не запрашивать подтверждение.
  --dry-run      Показать, что будет удалено, но не удалять.
  -h, --help     Показать это сообщение.

Пример:
  $(basename "$0") --name Logisim --user --dry-run
EOF
}

NAME=""
SCOPE="user"
CONFIRM="no"
DRY_RUN="no"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --name) NAME="$2"; shift 2;;
    --user) SCOPE="user"; shift;;
    --system) SCOPE="system"; shift;;
    --yes) CONFIRM="yes"; shift;;
    --dry-run) DRY_RUN="yes"; shift;;
    -h|--help) _usage; exit 0;;
    *) echo "Неизвестный аргумент: $1"; _usage; exit 2;;
  esac
done

if [[ -z "$NAME" ]]; then
  echo "Ошибка: --name обязателен." >&2
  _usage
  exit 2
fi

# Составим список кандидатов на удаление
declare -a TO_REMOVE

# desktop files
TO_REMOVE+=("$HOME/.local/share/applications/${NAME}.desktop")
TO_REMOVE+=("/usr/share/applications/${NAME}.desktop")
TO_REMOVE+=("$HOME/.local/share/applications/${NAME,,}.desktop")
TO_REMOVE+=("/usr/share/applications/${NAME,,}.desktop")

# wrapper locations
TO_REMOVE+=("$HOME/.local/bin/${NAME}")
TO_REMOVE+=("/usr/local/bin/${NAME}")

# icons (различные расширения и размеры)
ICON_PATTERNS=("$HOME/.local/share/icons/hicolor/*/apps/${NAME}.*" "/usr/share/icons/hicolor/*/apps/${NAME}.*" "$HOME/.local/share/icons/${NAME}.*" "/usr/share/icons/${NAME}.*")

# Добавим найденные иконки
for pat in "${ICON_PATTERNS[@]}"; do
  for f in $(ls $pat 2>/dev/null || true); do
    TO_REMOVE+=("$f")
  done
done

# Filenames dedupe
mapfile -t UNIQUE_TO_REMOVE < <(printf "%s\n" "${TO_REMOVE[@]}" | awk '!x[$0]++')

if [[ ${#UNIQUE_TO_REMOVE[@]} -eq 0 ]]; then
  echo "Нечего удалять для имени '$NAME'."; exit 0
fi

# Покажем список
echo "Будут рассмотрены для удаления (scope=$SCOPE):"
for f in "${UNIQUE_TO_REMOVE[@]}"; do
  # filter by scope: если scope=user — пропускаем системные пути
  if [[ "$SCOPE" == "user" ]]; then
    if [[ "$f" == /usr/* || "$f" == /etc/* ]]; then
      continue
    fi
  fi
  printf "  %s\n" "$f"
done

if [[ "$DRY_RUN" == "yes" ]]; then
  echo "Dry-run: никаких файлов удалено не будет."; exit 0
fi

if [[ "$CONFIRM" != "yes" ]]; then
  read -r -p "Удалить перечисленные файлы? [y/N] " reply
  case "$reply" in
    [Yy]|[Yy][Ee][Ss]) ;;
    *) echo "Отменено."; exit 0;;
  esac
fi

# Удалим файлы
EXIT_CODE=0
for f in "${UNIQUE_TO_REMOVE[@]}"; do
  if [[ "$SCOPE" == "user" && ( "$f" == /usr/* || "$f" == /etc/* ) ]]; then
    # пропустить системные
    continue
  fi
  if [[ -e "$f" ]]; then
    if [[ -w "$f" || $(id -u) -eq 0 ]]; then
      rm -v "$f" || EXIT_CODE=1
    else
      echo "Нет прав на удаление $f — пробую sudo..."
      sudo rm -v "$f" || EXIT_CODE=1
    fi
  fi
done

if [[ $EXIT_CODE -eq 0 ]]; then
  echo "Удаление завершено."; exit 0
else
  echo "Некоторые файлы не удалось удалить. Проверьте вывод выше."; exit 3
fi
