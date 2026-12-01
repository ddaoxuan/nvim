#!/usr/bin/env bash
# Headless smoke tests for this config: LSP attach + definition/hover, and
# conform format-on-save, against small fixture projects.
#
# Usage: tests/run.sh [OUT_DIR]
# Fixtures are built in $TMPDIR/nvim-tests-fixtures (npm installs are cached).
# Results go to OUT_DIR (default: a new timestamped folder in $TMPDIR).
# Prints one PASS/FAIL line per case and exits non-zero if any case fails.
set -u

HERE="$(cd "$(dirname "$0")" && pwd)"
TMP="${TMPDIR:-/tmp}"
TMP="${TMP%/}"
FIX="$TMP/nvim-tests-fixtures"
OUT="${1:-$TMP/nvim-tests-$(date -u +%Y%m%dT%H%M%SZ)}"
mkdir -p "$OUT" "$FIX"

# ---------- fixtures ----------
mk() { mkdir -p "$(dirname "$1")" && cat > "$1"; }

ts_project() {
    mk "$1/package.json" <<< '{ "name": "fixture", "private": true }'
    mk "$1/tsconfig.json" <<< '{ "compilerOptions": { "strict": true, "target": "ES2022", "module": "ESNext" } }'
    mk "$1/index.ts" <<'EOF'
export function greet(name: string): string {
    return `hi ${name}`;
}

console.log(greet("dave"));
EOF
}

mk "$FIX/lua/main.lua" <<'EOF'
local function greet(name)
    return 'hi ' .. name
end

print(greet('dave'))
EOF
mk "$FIX/py/main.py" <<'EOF'
def greet(name: str) -> str:
    return "hi " + name


print(greet("dave"))
EOF
mk "$FIX/c/main.c" <<'EOF'
#include <stdio.h>

int add(int a, int b) { return a + b; }

int main(void) {
    printf("%d\n", add(1, 2));
    return 0;
}
EOF
ts_project "$FIX/ts"
ts_project "$FIX/biome"
echo '{}' > "$FIX/biome/biome.json"
ts_project "$FIX/eslint"
mk "$FIX/eslint/eslint.config.mjs" <<< 'export default [{ rules: { "no-console": "error" } }];'
mk "$FIX/eslint/index.js" <<'EOF'
function greet(name) {
    return "hi " + name;
}

console.log(greet("dave"));
EOF
mk "$FIX/tw/tailwind.config.js" <<< 'module.exports = { content: ["./*.html"] };'
mk "$FIX/tw/package.json" <<< '{ "name": "tw-fixture", "private": true }'
mk "$FIX/tw/index.html" <<< '<div class="flex p-4"></div>'

ts_project "$FIX/oxc"
mk "$FIX/oxc/package.json" <<< '{ "name": "oxc-fixture", "private": true, "devDependencies": { "oxfmt": "^0.80.0", "oxlint": "^1.95.0" } }'
mk "$FIX/oxc/.oxlintrc.json" <<< '{ "rules": { "no-console": "error", "no-var": "error" } }'
mk "$FIX/oxc/.oxfmtrc.json" <<< '{}'
mk "$FIX/oxc/index.ts" <<'EOF2'
export function greet(name: string): string {
    return `hi ${name}`;
}

var count = 1;
console.log(greet("dave"), count);
EOF2

for d in lua py c ts biome eslint tw oxc; do
    [ -d "$FIX/$d/.git" ] || git -C "$FIX/$d" init -q
done
[ -x "$FIX/eslint/node_modules/.bin/eslint" ] || (cd "$FIX/eslint" && npm i -D eslint@9 --silent >/dev/null 2>&1)
[ -x "$FIX/oxc/node_modules/.bin/oxlint" ] || (cd "$FIX/oxc" && npm i --silent >/dev/null 2>&1)
[ -x "$FIX/tw/node_modules/.bin/tailwindcss" ] || (cd "$FIX/tw" && npm i -D tailwindcss@3 --silent >/dev/null 2>&1)

# Formatting fixtures are rewritten every run, so each starts unformatted.
rm -rf "$FIX/fmt"
mk "$FIX/fmt/plain/doc.md" <<< $'# Title\n*  item'
mk "$FIX/fmt/plain/a.lua" <<< 'local x = {1,2}'
mk "$FIX/fmt/plain/c.toml" <<< 'a=1'
mk "$FIX/fmt/plain/d.ts" <<< 'const x = {a:1}'
mk "$FIX/fmt/plain/e.json" <<< '{"a":1}'
mk "$FIX/fmt/plain/f.html" <<< '<div><p>hi</p></div>'
mk "$FIX/fmt/biome/d.ts" <<< 'const x = {a:1}'
echo '{}' > "$FIX/fmt/biome/biome.json"
mk "$FIX/fmt/oxc/d.ts" <<< 'const x = {a:1}'
mk "$FIX/fmt/oxc/c.toml" <<< 'a=1'
mk "$FIX/fmt/oxc/doc.md" <<< $'# Title\n*  item'
echo '{}' > "$FIX/fmt/oxc/.oxfmtrc.json"
mk "$FIX/fmt/oxc-pkg/d.ts" <<< 'const x = {a:1}'
mk "$FIX/fmt/oxc-pkg/package.json" <<< '{ "name": "oxc-pkg", "private": true, "scripts": { "fmt": "oxfmt" }, "devDependencies": { "oxfmt": "^0.80.0" } }'
git -C "$FIX/fmt/oxc" init -q
git -C "$FIX/fmt/oxc-pkg" init -q
git -C "$FIX/fmt/plain" init -q
git -C "$FIX/fmt/biome" init -q

# Install what a normal (non-headless) start would install.
(cd "$TMP" && nvim --headless -c "luafile $HERE/mason_install.lua" 2>&1 | tail -1)

# ---------- cases ----------
# LSP: name | dir | file | line | col | clients that must attach | definition expected (yes/no) | diagnostic text expected | clients that must not attach | command that must change the buffer
LSP_CASES=(
    "lua|lua|main.lua|5|6|lua_ls|yes||stylua"
    "python|py|main.py|5|6|pyright|yes||"
    "c|c|main.c|6|19|clangd|yes||"
    "ts|ts|index.ts|5|12|vtsls|yes||tailwindcss,biome,eslint,oxlint,oxfmt"
    "biome|biome|index.ts|5|12|biome,vtsls|yes||tailwindcss,oxlint"
    "eslint|eslint|index.js|5|12|eslint,vtsls|yes|Unexpected console statement|tailwindcss,oxlint"
    "tailwind|tw|index.html|1|12|tailwindcss|no||"
    "oxlint|oxc|index.ts|6|12|oxlint,vtsls|yes|Unexpected console statement|biome,eslint,tailwindcss,oxfmt|LspOxlintFixAll"
)
# Format: name | file (under fmt/) | expected formatter list
FMT_CASES=(
    "fmt-lua|plain/a.lua|stylua"
    "fmt-toml|plain/c.toml|taplo"
    "fmt-ts|plain/d.ts|prettier"
    "fmt-md|plain/doc.md|prettier"
    "fmt-json|plain/e.json|prettier"
    "fmt-html|plain/f.html|htmlbeautifier"
    "fmt-ts-biome|biome/d.ts|biome"
    "fmt-ts-oxfmt|oxc/d.ts|oxfmt"
    "fmt-toml-oxfmt|oxc/c.toml|oxfmt"
    "fmt-md-oxfmt|oxc/doc.md|oxfmt"
    "fmt-ts-oxfmt-pkg|oxc-pkg/d.ts|oxfmt"
)

for c in "${LSP_CASES[@]}"; do
    IFS='|' read -r name dir file line col want _ _ _ cmd <<< "$c"
    want_lua="{$(printf '%s' "$want" | sed "s/[^,][^,]*/'&'/g")}"
    (cd "$FIX/$dir" && nvim --headless "$file" \
        -c "lua LSP_CHECK={line=$line,col=$col,want=$want_lua,cmd='$cmd',out='$OUT/$name.txt'}" \
        -c "luafile $HERE/lsp_check.lua" > "$OUT/$name.log" 2>&1) &
done
wait

for c in "${FMT_CASES[@]}"; do
    IFS='|' read -r name file _ <<< "$c"
    (cd "$FIX/fmt/$(dirname "$file")" && nvim --headless "$(basename "$file")" \
        -c "lua FMT_OUT='$OUT/$name.txt'" \
        -c "luafile $HERE/fmt_check.lua" > "$OUT/$name.log" 2>&1)
done

# ---------- report ----------
fail=0
report() { # status name detail
    printf '%-4s %-17s %s\n' "$1" "$2" "$3"
    [ "$1" = PASS ] || fail=1
}

for c in "${LSP_CASES[@]}"; do
    IFS='|' read -r name _ _ _ _ want_clients want_def want_diag forbid cmd <<< "$c"
    r="$OUT/$name.txt"
    if [ ! -f "$r" ]; then report FAIL "$name" "no result (see $OUT/$name.log)"; continue; fi
    clients=$(sed -n 's/^clients=//p' "$r")
    def=$(sed -n 's/^definition=//p' "$r")
    problems=""
    for want in ${want_clients//,/ }; do
        case ",$clients," in *",$want,"*) ;; *) problems+=" missing:$want" ;; esac
    done
    for bad in ${forbid//,/ }; do
        case ",$clients," in *",$bad,"*) problems+=" unexpected:$bad" ;; esac
    done
    if [ -n "$cmd" ] && ! grep -q "^cmd_changed=true" "$r"; then problems+=" :$cmd-no-change"; fi
    if [ "$want_def" = yes ] && [ "$def" = nil ]; then problems+=" no-definition"; fi
    if [ -n "$want_diag" ] && ! grep -q "$want_diag" "$r"; then problems+=" no-diag:'$want_diag'"; fi
    if [ -z "$problems" ]; then
        report PASS "$name" "clients=$clients def=$def"
    else
        report FAIL "$name" "clients=$clients def=$def$problems"
    fi
done

for c in "${FMT_CASES[@]}"; do
    IFS='|' read -r name _ want <<< "$c"
    r="$OUT/$name.txt"
    if [ ! -f "$r" ]; then report FAIL "$name" "no result (see $OUT/$name.log)"; continue; fi
    line=$(cat "$r")
    case "$line" in
        "formatters=[$want] result=ok changed=true") report PASS "$name" "$line" ;;
        *) report FAIL "$name" "$line (want formatters=[$want] result=ok changed=true)" ;;
    esac
done

echo "results: $OUT"
exit $fail
