# Setup's own tools

## Nav

App with shell wrapper for managing, operating and navigating through the destinations,
which are either a task or a navigation target (directory, file, command, message), or all together

- Usage: navapp [COMMAND] [ARGS]

```
Commands:
  list [<group>] [-c|-s]           lists dests (of the group)
  list-filter <cond> [-c|-s]       lists dests satisfying condition
  present [<layout>] [--static]    interactive panes from config or provided one (--static prints once)
  get <dest> [args] [-c|-s]        prints the resolved target of the dest with args expanded
  get-filter <cond> [-c|-s]        prints dest_name of the first dest satisfying condition
  msg-get <dest> [args] [-c|-s]    prints the message of the dest
  file-get <dest> [args] [-c|-s]   prints the file of the dest
  edit <dest> [-c|-s]              edits a dest line in place (readline, prefilled)
  rm <dest> [-f] [-c|-s]           removes a dest (asks for confirmation unless -f)
  query <query> [-f]               allows to query the navdict into stdout ([-f] adds the field header)
  get-startup                      prints the startup command from config
  dates [--upcoming [N]]           lists dests with dates, sorted by date (also --past, --reverse, --all, --limit N)
  edit-group <group>               edits a group body in $EDITOR
  add <group> [line]               appends a dest line to a group (prompts if no line)

Flags:
  -c  reuse the previously compiled filter
  -s  compile the filter but do not cache it
```

### Present

`nav present [<layout>]` opens the interactive panes configured by the `present`
setting, or from a layout passed as the first argument. `--static` prints the
composed panes once as plain text

```text
H(...)   horizontal split
V(...)   vertical split
```

Pane leaves:

| Leaf | Meaning |
| --- | --- |
| `pane:groups` | groups with dest counts; selecting one drives `pane:list` |
| `pane:list` | dests of the selected group (all dests when no group is selected) |
| `pane:list:all` | all dests |
| `pane:list:group=NAME` | dests of a literal group |
| `pane:list:filter=EXPR` | dests matching a query filter expression |
| `pane:detail` | fields of the selected dest |
| `pane:stats` | totals, groups, kinds, due/overdue and missing paths |
| `pane:attention[:DAYS]` | overdue/soon dates and missing paths (default 7 days) |
| `pane:dates` | dated dests in ascending date order |
| `pane:battery[:MODE][:UNITS]` | ascii-art battery; `MODE` is `horiz` (default) or `vert`; `UNITS` is width normally, cell count in vertical mode |
|                             | defaults are 15 horizontal / 7 vertical |
| `pane:weather` | cached wttr.in weather (multiline cache, 30 min TTL) |
| `pane:cmd:SHELL` | shell command output |

Battery examples: `pane:battery:horiz:10` (horizontal width 10),
`pane:battery:vert` (vertical cell count 7), `pane:battery:vert:10` (vertical
cell count 10).

Weather is cached at `${XDG_CACHE_HOME:-~/.cache}/nav/wttr`. The pane reads
all cache lines, refreshes the cache through `wttr.in` when it is older than 30
minutes, and falls back to the cached lines if fetching fails. Fetching requires
`curl` and network access; without either, a stale or unavailable cache is shown.

Every leaf must start with `pane:`. Bare shell-command leaves are not
supported; use `pane:cmd:SHELL` instead. Leaves can contain commas and
parentheses inside quotes or balanced parentheses. Panes share
`$group`/`$dest` selection context.

Keys: `Tab`/`Shift-Tab` (or left/right arrows) focus, `j`/`k` (or up/down)
move, `Enter` go, `m` msg, `f` file, `e` edit, `r` rm, `R` reload, `q` quit.
`navapp present` prints only the selected dest and returns the action as an exit
status: `0` quit/no selection, `10` go, `11` msg, `12` file, `13` edit,
`14` rm, `1` error. The `nav` wrapper dispatches those codes to the existing
commands.

Example:

```ini
present=@VH(V(pane:groups,pane:list,pane:detail), V(pane:weather,pane:dates,pane:attention,pane:stats))
```

### Nav file format

- Destination format:
`<destination name> = [@D<directory>][@M<message>][@F<file>][@T<date YYYY-MM-DD>][@C<command to run>][@L<level>][@S<style num>][@K<kind>]`.
Entry required to have either dir, msg, file or a command to run, otherwise
entry is ignored.
`@T` accepts `YYYY-MM-DD` (or `YYYY/M/D`) and is normalized; an invalid date is
a parse error. `@` introduces a field specifier, so a literal `@` inside a field
is written `@@`

| Tag | Field |
| --- | --- |
| `@D` | dir |
| `@M` | msg |
| `@F` | file |
| `@C` | cmd |
| `@L` | level |
| `@S` | style |
| `@K` | kind |
| `@T` | date |
| `@V` | settings value |

  - Dest kind is a symbolic icon placed instead of the bullet in listings and
tab-completion if a kind is presented; an empty kind is rendered as `-`. There
are some hardcoded mappings (they can also be overridden)
    - closed=`X`
    - started=` `
    - finished=`-`
    - ongoing=`>`
    - dest - displays prioritized return type of `get <dest>` logic:
      - `C` - cmd
      - `D` - dir
      - `M` - msg
      - `F` - file

- Destination group style:
`[<group name>, <style>]`. Style is an 8-bit color: foreground in the low 4
bits, background in the high 4 bits (ANSI-16 color numbers, `0` = terminal
default). A dest's own `@S` overrides its group's style; omitting the group
style leaves the group unstyled. Colors are rendered as ANSI-16 escapes by
`list`, `list-filter` and `dates` (only when stdout is a terminal).

#### Settings group format

Should be the first group in the file, designated as `[@SETTINGS]` ini-format group
each value denoted with @V setting specifier

- Destination field priority:
Specifies the `go <dest>` fields priority from higher to lower (default order
is shown below)

```ini
priority=@Vcmd,dir,file,msg
```

- UI click response:
Specifies the default go-mode behaviour on dest click (go / msg-go / file-go)
(default option is shown below)

```ini
on_click=@Vgo
```

- Startup command:
Specifies the command to run on machine startup. It runs in a fullscreen
interactive zsh with the nav wrapper loaded, and leaves an interactive shell
afterward. Use `nav present` here so present actions are dispatched by the
wrapper.

```ini
on_startup=@Vnav present <optional startup layout>
```

- Dest kind mappings:
Specifies kind -> symbol mappings (default ones are shown below)

```ini
kinds_map=@Vclosed=X,started=' ',finished=-,ongoing=>
```

### Writing to the navdict

`edit`, `rm`, `add` and `edit-group` rewrite `~/.config/navdict.ini` in place:

- `edit <dest> [-c|-s]` — edits one dest line with readline, prefilled with the
  current line. Like the filtering commands, `-c` reuses the previously compiled
  filter and `-s` avoids caching the new one.
- `rm <dest> [-f] [-c|-s]` — removes the matching dest after a `[y/N]`
  confirmation (`-f` skips it); same `-c`/`-s` semantics.
- `add <group> [line]` — appends a dest line (prompts when no line is given).
- `edit-group <group>` — edits the group body in `$EDITOR`.

Writes go to a temporary file that is renamed over the navdict, so an
interrupted write never leaves a truncated file. Comments, blank lines and
ordering are preserved.

### Shell usage
Can be used as shell shorthands for the destinations by command substitution (e.g
$EDITOR $(navapp file-get <dest>) for opening dest's file)
Shell wrapper is provided by `./utils/shsharedfuncs.sh` as nav() func

- Destinations completion - completion of destinations with symbolic destination
kind icon and the dest's terminal color by `./utils/_nav`. `navapp dests-list`
emits `color-params <TAB> display <TAB> value`; `_nav` shows the display and
inserts the value, applying the color through zsh's `list-colors` so columns stay
aligned

### Argument expansion

`@C`, `@D`, `@F` or `@M` fields can have positional args which are expanded if
returned by `get`, `msg-get` or `file-get` call (max args amount is 10,
not used vars placeholders are erased during expansion):

- `@0`, `@1`, ... , `@9` - the corresponding argument, zero-based
- `@@` - a literal `@`
- an out-of-range reference, e.g `@9` with a single provided arg, is erased;
a `@` not followed by a digit or `@` is kept as-is

Example: for the dest `fw = @Cfirefox --new-window @0`, `navapp get fw google.com`
returns `firefox --new-window google.com` with return code, corresponding to
cmd field, which can be executed by shell wrapper

### Query syntax
SQL-like syntax for querying the navdict, `<cond>` args should contain only
expression, `<query>` can use entire syntax

- Supported operators: `=`, `!=`, `<`, `<=`, `>`, `>=`, `&&`, `||`, `!`
  (`< > <= >=` compare strings lexicographically when both operands are strings)
- Supported funcs:
  - `IS_DIR(dir)` - `yes` when the string argument is an existing directory
  - `IS_GIT(dir)` - `yes` when the string argument is a git repository
  - `TODAY()` - today's date as `YYYY-MM-DD`
  - `DAYS_UNTIL(date)` - whole days from today until `date` (negative if past)
- Supported keywords: `SELECT`, `WHERE`, `ORDER`, `BY`, `ASC`, `DESC`, `LIMIT`
- Columns:
  - `dest` - dest name
  - `dir` - dest directory
  - `msg` - dest message
  - `file` - dest file
  - `cmd` - dest command
  - `group` - group name of the dest
  - `level` - dest level
  - `style` - dest style
  - `kind` - dest kind
  - `date` - dest date as `YYYY-MM-DD` (empty when unset)

Output is comma-separated rows without a header. Pass `-f` (or `--fields`)
to prepend a header line with the selected field names, e.g.
`nav query "SELECT dest, level WHERE group = 'todo'" -f`.

Clauses follow SQL order:
`SELECT <cols> [WHERE <expr>] [ORDER BY <col> [ASC|DESC], ...] [LIMIT <n>]`.
`LIMIT` is applied after sorting, and `ORDER BY` defaults to `ASC`. Because
`date` is a normalized ISO string, `date >= TODAY()` / `date < TODAY()` work
directly; guard unset dates with `date != ''`.

#### Compilation
All the filtering commands implemented using stack machine filtering, for instance,
`nav list <group>` is just shorthand for `nav list-filter "group = '<group>'"`,
so all the filtering commands emits opcodes and can reuse them

- Last compiled opcode is stored by default in `~/.cache/nav/opcode.bin`
and can be reused by passing the `-c` flag to a filtering command

- It is possible to pass the `-s` flag to a filtering command
to avoid caching opcode (empty filters, like in `nav list` without specified group,
are not cached)

#### Examples

- `nav list-filter "group = 'todo' && level > 0 && kind = 'suspended'"` - to
list prioritized todo destinations with suspended kind

- `nav query "SELECT dest, level WHERE group = 'todo' && level > 0 && kind =
'suspended'"` - to query prioritized todo destinations with suspended kind

- `nav query "SELECT dest WHERE IS_DIR(dir)"` - to query destinations whose
directory exists

- `nav query "SELECT dest WHERE !IS_DIR(dir)"` - to query destinations whose
directory does not exist

- `nav query "SELECT dest, date WHERE date != '' ORDER BY date LIMIT 5"` - to
get the 5 nearest dates

- `nav query "SELECT dest WHERE DAYS_UNTIL(date) <= 7 && date != ''"` - to query
destinations due within a week

- `nav dates --upcoming 7` - same, via the dedicated dates command

### Usage examples

- Creating of a dest as a shortcut for per git dest command execution of specified
group, so e.g `nav go exec-repo todo "cd \$ddir && git diff --quiet HEAD"`
will mark each todo git directory dest as `+` (no staged or unstaged changes) or `-`
(has staged or unstaged changes):
```txt
exec-repo=@Cnav query "SELECT dir WHERE IS_GIT(dir) && group = '@0'" | while IFS= read -r ddir; do (@1) && echo "\"$ddir\": +" || echo "\"$ddir\": -"; done
```

## XTemplate

Gtkmm3 app for using and creating clipboard xtemplates

### Features

- Storing of xtemplates in a file at ~/.config/xtemplate.d/xtemplate.txt with
opportunity to manage multiple xtemplate files
    1. Location of the default file can be changed in config
- Opportunity to use hardcoded config as include/xtemplate/xtemplate_hardcoded.h file
    1. Hardcoded xtemplates' displaying can be toggled via toolbar checkbox
- Conditional blocks in xtemplate bodies via an AST (`##IF_*` / `##END`)
- Shell command output (`##COMMAND`), capture (`##CAPTURE`) and iteration (`##FOREACH`)
- Possibility to reuse templates by recursive rendering with ##XTEMPLATE directive
- Exposed rendering API via CLI mode (rendering, xtemplates listing, xtemplates' vars listing)
- GTK-free CLI build (`-DXTEMPLATE_BUILD_GUI=OFF`)

### Config file format

Config file is a .ini file with the following sections

| Key | Value |
| --- | ----- |
| DefaultPath | Path to fallback xtemplate file location, default is `~/.config/xtemplate.d/xtemplate.txt` |
| LastPathIdx | Idx of a last used xfile from cache list paths, preffered over DefaultPath |
| RenderEmptyVals | If set to 'true', `$varname` is rendered even for an empty string |

- Cache list - Ini group, representing set of ever opened xfiles:

```ini
[CacheList]
path1=<unused space>
path2=<unused space>
```

### Template file format

File contains xtemplates records separated by empty lines

#### Template record format

- First line is the xtemplate name
- Second line is the "TAGS:" with comma separated xtemplate's tags
- Third line is the "VARS:" with comma separated xtemplate's vars records
  - Each var record is `type; name` (semicolon-separated) with snake-case name
  - If only one word is given, it is considered as a var name with empty type
- Rest of the lines is the xtemplate's body in `"<TEMPLATE_BODY>"` tags
- Inside the body, variables are referenced by name as `$varname`

#### Template vars' types

Full type grammar (left → right, no overlapping separators): `base[:options][=deps][tags]; name`

| Type | Description |
| --- | --- |
| PlainText | Conventional for actual plaintext, gray highlighting |
| XCHECKBOX | Logical variable for conditions; rendered as checkbox (`ON`/`OFF`) |
| XVARIANT:a-b-c | Choice variable for conditions; rendered as combobox with options `a`, `b`, `c` |
| XVARIANT | Same, but free-text entry when no options are listed |
| (any other) | Rendered as a text entry in the render menu |

##### Depends-on syntax

Append `=controller[-...]` to the type (after any `XVARIANT:` options). Controllers are separated by `-` so commas stay reserved for the VARS record list. Example: `XVARIANT:a-b-c=ctrl1-!ctrl2`

| Token | Meaning |
| --- | --- |
| `=var` | Enable when `var` is active/non-empty for checkbox/other type |
| `=var(value)` | Enable when `var` is equal to `value` for all the types except checkbox (otherwise value will be ignored) |
| `=!var` | Inverts condition |
| `=a-!b` | Multiple controllers — dependent is active only when **all** conditions hold (AND) |

##### Tag syntax

| Tag | Meaning |
| --- | --- |
| `REQUIRED` | Blocks GUI and CLI rendering if the var is missing/empty. For checkboxes/variants is meaningful in cli mode |

#### Directives

Template's variables can be used in conditional blocks and conditional variables can be used outside of conditions too.
`$` vars' name prefix is optional here

| Directive | Meaning |
| --- | --- |
| `##ERROR message` | Abort render; message is the rest of the line (`$vars` expanded), manual way to implement complex logic |
| `##SET var rest...` | Set/replace `var` to the rest of the line (expanded) |
| `##CLEAR var` | Clear `var` |
| `##XTEMPLATE name [--xfile PATH] [--NAME VALUE]` | Render xtemplate inside, optionally overriding its variables. `-xfile` to use different file. Indent is controlled by `--indent`. |
| `##COMMAND [n] command` | Run `command` via the shell and insert its stdout. `$vars` are expanded first; the optional first argument adds `n` spaces of indent and may itself be a `$var` expanding to a number (a non-numeric first token is part of the command). A non-zero exit aborts rendering (append `\|\| true` to ignore it). |
| `##CAPTURE var command` | Run `command` via the shell and store its stdout in `var` without inserting it. `$vars` are expanded first; trailing newlines are stripped (like shell command substitution). A non-zero exit aborts rendering. |
| `##FOREACH var IN list` | Repeat the block until `##END`, setting `var` to each item and `index` to the 0-based position. Inline lists split on commas (items are trimmed); a value containing newlines splits on newlines (items are trimmed). Empty items are skipped. `index` is reserved and restored after nested loops. |
| `##IF_ON var` | Start a chain; take when checkbox var is `ON` |
| `##IF_OFF var` | Start a chain; take when checkbox var is `OFF` |
| `##IF_EQ var value` | Start a chain; take when var equals value |
| `##IF_NEQ var value` | Start a chain; take when var differs from value |
| `##IF_EMPTY var` | Start a chain; take when var is empty (equivalent to `##IF_EQ var ""`) |
| `##IF_NEMPTY var` | Start a chain; take when var is not empty (equivalent to `##IF_NEQ var ""`) |
| `##ELIF_ON/OFF/EQ/NEQ/EMPTY/NEMPTY` | Next branch in the same chain |
| `##ELSE` | Final fallback branch |
| `##END` | Closes the current `##IF`/`##ELIF`/`##ELSE` chain or `##FOREACH` block |

`##COMMAND` and `##CAPTURE` execute shell commands embedded in the template;
only render templates you trust.

```text
##CAPTURE branch git rev-parse --abbrev-ref HEAD
##IF_EQ branch main
on main
##ELSE
on $branch
##END
##FOREACH item IN one,two
- $item ($index)
##END
```

### Cli mode

- Usage: xtemplate [OPTIONS]

```
Options:
  -h, --help            Show this help message and exit
  --xfile PATH          Xtemplate file to use
  --xtemplate NAME      Xtemplate to render
  --indent INT          Additional indent for nested xtemplate bodies (0..255)
  -v, --var NAME=VALUE  Set a template variable (repeatable)
  --NAME VALUE          Legacy form: set variable NAME
  --                    Treat all remaining arguments as NAME=VALUE assignments
  --check               Parse and validate without running ##COMMAND; prints OK on success
  --list-xtemplates     List xtemplates
  --list-variables      List vars for the chosen xtemplate
```

`-v/--var NAME=VALUE` avoids the flag/name collision (e.g. a template variable
literally named `indent` or `var`) and keeps values starting with `-`
unambiguous; the legacy `--NAME VALUE` form still works for other names.
`--check` parses the selected template, resolves the nested `##XTEMPLATE` calls
it reaches, and renders with shell commands and runtime `##ERROR` guards
disabled, so it is safe to run on untrusted templates; it does not enforce
`[REQUIRED]` vars.

A GTK-free CLI build is available with
`cmake -S . -B build -DXTEMPLATE_BUILD_GUI=OFF` (the binary is `xtemplate`).
With the default `XTEMPLATE_BUILD_GUI=ON`, both `xtemplate` (GUI, also accepts
CLI arguments) and `xtemplate-cli` are built.

## License

Original setup material and program source are licensed under the BSD Zero
Clause License (0BSD). Bundled third-party files retain their upstream
licenses; see `LICENSE` for the full notices.

`navapp` links GNU Readline (GPL-3.0-or-later), so distributed binaries that
link it must comply with the GPL even though the navapp source itself is 0BSD.
