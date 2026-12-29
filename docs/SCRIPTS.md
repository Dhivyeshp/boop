# Showing something from a script

Any app or script can put a short message beside the camera by opening a link:

```bash
open "boop://show?text=Build+done"
```

| Part | What it does | Without it |
| --- | --- | --- |
| `text` | The message, up to 60 characters | Nothing shows |
| `symbol` | The name of an [SF Symbol](https://developer.apple.com/sf-symbols/) | A bell |
| `seconds` | How long it stays, from 1 to 30 | 4 |

Spaces are written as `+` or `%20`.

## Builds and other long commands

Paste this into Terminal once:

```bash
cat >> ~/.zshrc <<'BOOP'
boop() {
  local name=$(printf %.40s "$*" | xxd -p | tr -d '\n') result
  pgrep -xq Boop && open -g "boop://start?shell=$$&name=$name"
  "$@"
  result=$?
  pgrep -xq Boop && open -g "boop://finish?shell=$$&code=$result"
  return $result
}
BOOP
source ~/.zshrc
```

Then write `boop` in front of a command, as in `boop npm run build`. The notch counts along while it runs, and says how it went.

## Claude Code

Boop's settings have a switch for this, under Alerts. It adds three hooks to `~/.claude/settings.json`, which open `boop://claude?did=finish`,
`did=ask` or `did=approve`. Switching it off takes them out again. Before changing the file, Boop saves a copy next to it as `settings.before-boop.json`.

In quiet mode none of this shows.
