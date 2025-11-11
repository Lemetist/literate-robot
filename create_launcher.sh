#!/usr/bin/env bash
set -euo pipefail

# Скрипт для создания лаунчера для JAR-приложения под Linux.
# Что делает:
# - Проверяет наличие JAR
# - Копирует или генерирует иконку (SVG) в ~/.local/share/icons/
# - Создаёт исполняемый wrapper в ~/.local/bin/
# - Создаёт .desktop файл (в текущей папке или установит в ~/.local/share/applications/ при --install)

usage(){
  cat <<EOF
Usage: $0 --jar /path/to/app.jar --name "AppName" [--icon /path/to/icon.png|svg] [--install]

--jar    Path to the .jar file (required)
--name   Application name for menu/launcher (required)
--icon   Optional path to an icon (png, svg, ico). If omitted, a simple SVG icon will be generated.
--install  If present, the .desktop file will be copied to ~/.local/share/applications/ and the wrapper to ~/.local/bin/

Example:
  $0 --jar ./logisim-generic-2.7.1.jar --name Logisim --icon ./logisim.png --install
EOF
}

JAR=""
NAME=""
ICON=""
INSTALL=false

while [[ $# -gt 0 ]]; do
  case "$1" in
    --jar) JAR="$2"; shift 2;;
    --name) NAME="$2"; shift 2;;
    --icon) ICON="$2"; shift 2;;
    --install) INSTALL=true; shift 1;;
    -h|--help) usage; exit 0;;
    *) echo "Unknown arg: $1"; usage; exit 2;;
  esac
done

if [[ -z "$JAR" || -z "$NAME" ]]; then
  echo "--jar and --name are required"
  usage
  exit 2
fi

if [[ ! -f "$JAR" ]]; then
  echo "JAR not found: $JAR"
  exit 3
fi

# Prepare directories
ICON_DIR="$HOME/.local/share/icons"
APP_DIR="$HOME/.local/share/applications"
BIN_DIR="$HOME/.local/bin"

mkdir -p "$ICON_DIR" "$APP_DIR" "$BIN_DIR"

# Determine icon destination
ICON_DEST=""
if [[ -n "$ICON" ]]; then
  if [[ ! -f "$ICON" ]]; then
    echo "Icon file not found: $ICON"
    exit 4
  fi
  ext="${ICON##*.}"
  ICON_DEST="$ICON_DIR/${NAME// /_}.$ext"
  cp -f "$ICON" "$ICON_DEST"
  echo "Скопирована иконка в: $ICON_DEST"
else
  # generate simple SVG icon (no deps)
  ICON_DEST="$ICON_DIR/${NAME// /_}.svg"
  cat > "$ICON_DEST" <<SVG
<svg xmlns="http://www.w3.org/2000/svg" width="256" height="256">
  <rect width="100%" height="100%" fill="#2b90d9"/>
  <text x="50%" y="54%" font-size="140" text-anchor="middle" fill="white" font-family="sans-serif">${NAME:0:1}</text>
</svg>
SVG
  echo "Сгенерирован SVG-иконка: $ICON_DEST"
fi

# Create wrapper
WRAPPER="$BIN_DIR/${NAME// /_}"
cat > "$WRAPPER" <<WR
#!/usr/bin/env bash
exec java -jar "$(realpath "$JAR")" "\$@"
WR
chmod +x "$WRAPPER"
echo "Создан wrapper: $WRAPPER"

DESKTOP_FILE="${NAME// /_}.desktop"
DESKTOP_PATH="./$DESKTOP_FILE"

cat > "$DESKTOP_PATH" <<DESKTOP
[Desktop Entry]
Name=$NAME
Exec=$WRAPPER %u
Icon=$ICON_DEST
Type=Application
Categories=Utility;
Terminal=false
DESKTOP

echo "Создан .desktop файл: $DESKTOP_PATH"

if [ "$INSTALL" = true ]; then
  cp -f "$DESKTOP_PATH" "$APP_DIR/"
  chmod 644 "$APP_DIR/$DESKTOP_FILE"
  echo "Установлен .desktop в: $APP_DIR/$DESKTOP_FILE"
  echo "Wrapper уже установлен в: $WRAPPER"
  echo "Если ~/.local/bin не в PATH, добавьте строку в ~/.profile или ~/.bashrc:
  export PATH=\"\$HOME/.local/bin:\$PATH\""
fi

echo "Готово. Чтобы увидеть приложение в меню, возможно потребуется перелогиниться или обновить кэш среды рабочего стола."

exit 0
