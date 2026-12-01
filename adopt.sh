#!/usr/bin/env bash
# 把本模板叠到一个已有的 Cocos Creator 工程上。
# 已存在的文件默认跳过，不用 --force 不会覆盖，也不会删除目标里多出来的文件。
# 用法: ./adopt.sh /path/to/cocos-project [--force] [--eslint] [--cursor]

set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
TARGET=""
FORCE=0
ESLINT=0
CURSOR=0

for arg in "$@"; do
  case "$arg" in
    --force) FORCE=1 ;;
    --eslint) ESLINT=1 ;;
    --cursor) CURSOR=1 ;;
    -*) echo "未知参数: $arg" >&2; exit 1 ;;
    *) TARGET="$arg" ;;
  esac
done

if [[ -z "$TARGET" ]]; then
  echo "用法: $0 /path/to/cocos-project [--force] [--eslint] [--cursor]" >&2
  exit 1
fi

TARGET="$(cd "$TARGET" && pwd)"

if [[ ! -f "$TARGET/package.json" && ! -d "$TARGET/assets" ]]; then
  echo "目标不像 Cocos 工程（没有 package.json 或 assets/）: $TARGET" >&2
  exit 1
fi

copy_file() {
  local rel="$1"
  local src="$ROOT/$rel"
  local dst="$TARGET/$rel"
  if [[ ! -f "$src" ]]; then
    echo "模板缺少 $rel" >&2
    exit 1
  fi
  if [[ -e "$dst" && "$FORCE" -ne 1 ]]; then
    echo "跳过（已存在） $rel"
    return
  fi
  mkdir -p "$(dirname "$dst")"
  cp "$src" "$dst"
  echo "写入 $rel"
}

copy_tree() {
  local rel="$1"
  local src="$ROOT/$rel"
  if [[ ! -d "$src" ]]; then
    echo "模板缺少目录 $rel" >&2
    exit 1
  fi
  while IFS= read -r -d '' file; do
    local relfile="${file#"$ROOT"/}"
    [[ "${file##*/}" == local.env || "${file##*/}" == .DS_Store ]] && continue
    copy_file "$relfile"
  done < <(find "$src" -type f -print0)
}

copy_file "AGENTS.md"
copy_tree "docs"
# Projects adopted with the earlier kit may have the links pointing backwards.
for skill in "$ROOT"/.agents/skills/*; do
  name="${skill##*/}"
  shared="$TARGET/.agents/skills/$name"
  legacy="$TARGET/.cursor/skills/$name"
  if [[ -L "$shared" && -d "$legacy" && ! -L "$legacy" && "$shared" -ef "$legacy" ]]; then
    unlink "$shared"
    mv "$legacy" "$shared"
    ln -s "../../.agents/skills/$name" "$legacy"
  elif [[ ! -e "$shared" && ! -L "$shared" && -d "$legacy" && ! -L "$legacy" ]]; then
    mkdir -p "$TARGET/.agents/skills"
    mv "$legacy" "$shared"
    ln -s "../../.agents/skills/$name" "$legacy"
  fi
done
copy_tree ".agents/skills"
if [[ "$CURSOR" -eq 1 ]]; then
  copy_tree ".cursor/rules"
  mkdir -p "$TARGET/.cursor/skills"
  for skill in "$ROOT"/.agents/skills/*; do
    name="${skill##*/}"
    link="$TARGET/.cursor/skills/$name"
    if [[ ! -e "$link" && ! -L "$link" ]]; then
      ln -s "../../.agents/skills/$name" "$link"
    fi
  done
fi
if ! grep -Fxq 'local.env' "$TARGET/.gitignore" 2>/dev/null; then
  printf '\nlocal.env\n' >> "$TARGET/.gitignore"
fi
copy_tree ".specify"
copy_tree "specs"

if [[ "$ESLINT" -eq 1 ]]; then
  if [[ -e "$TARGET/eslint.config.mjs" && "$FORCE" -ne 1 ]]; then
    echo "跳过（已存在） eslint.config.mjs"
    echo "宪法规则在模板的 kit/eslint.config.mjs，请手工并进现有配置。"
  else
    cp "$ROOT/kit/eslint.config.mjs" "$TARGET/eslint.config.mjs"
    echo "写入 eslint.config.mjs"
  fi
fi

echo
echo "完成。接下来："
echo "  1. cp .agents/skills/game-build/local.env.example .agents/skills/game-build/local.env"
echo "  2. 从 AGENTS.md 进入开发流程"
echo "  3. Creator 里安装 Funplay MCP，并在当前 agent 中配置面板给出的端点"
echo "  4. 第一次新玩法前: npx bmad-method install   （只选 Game Dev Studio）"
