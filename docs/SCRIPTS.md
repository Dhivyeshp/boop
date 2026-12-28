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

## When a long command is done

Put this in `~/.zshrc`, then write `boop` in front of a command:

```bash
boop() {
  "$@"
  local result=$?
  if [ $result -eq 0 ]; then
    open -g "boop://show?text=Done&symbol=checkmark.circle.fill"
  else
    open -g "boop://show?text=That+failed&symbol=xmark.octagon.fill&seconds=8"
  fi
  return $result
}
```

In quiet mode these messages don't show.
