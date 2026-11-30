# Neovim configuration

<<<<<<< HEAD
||||||| parent of f957a59 (Add signature help ghost text and use built-in multicursor)
A personal Neovim configuration built on [AstroNvim](https://github.com/AstroNvim/AstroNvim) v6, with lazy.nvim
managing the plugins. It has one user. This README is for that user and for an AI agent that works on the
repository: what the configuration needs, where things are, and how to check a change.

On top of AstroNvim it has language packs from AstroCommunity, Git that is changed only from the file tree,
debugging with nvim-dap-view, Jupyter cells in Python files, a preview of a Markdown buffer as github.com would
show it (`<Leader>gm`, see "Markdown preview"), and AI on `<Leader>A`: actions and a chat with a local model,
Claude or another provider, with the chat's tools in a sandbox. which-key shows the keys, and the header of each
file in lua/plugins/ says what that file changes.

## Install

```sh
git clone https://github.com/sud0t/AstroNvimTemplate.git ~/.config/nvim
nvim
```

Move an existing ~/.config/nvim, ~/.local/share/nvim, ~/.local/state/nvim and ~/.cache/nvim out of the way first.
The first start clones lazy.nvim (init.lua), which installs the plugins at the commits in lazy-lock.json. Mason
then installs the language servers, formatters and debug adapters.

## Requirements

The tests pass on Neovim 0.12.6. AstroNvim v6, which lua/lazy_setup.lua pins, refuses a Neovim older than 0.11.
Linux is assumed: lua/plugins/toggleterm.lua and lua/user/ai/claude_code.lua read /proc. The first start needs
`git`; every other program is needed only by the feature named.

| Program | What calls it |
|---|---|
| `git` | lazy.nvim's first start (init.lua); the file tree's Git keys and the commit window (lua/user/git.lua, lua/user/git_commit.lua) |
| `curl` | every AI request (lua/user/ai/stream.lua) |
| Ollama on localhost:11434 | the local model `qwen3:4b-instruct` of the AI actions and the chat (lua/user/ai/ollama.lua), and `qwen2.5-coder:1.5b-base` of the ghost-text completion (lua/plugins/minuet.lua) |
| `claude` (Claude Code) | Claude through its login: `<Leader>AC` (lua/user/ai/claude_code.lua) and the AI actions (lua/user/ai/claude.lua) |
| `claude-agent-acp` | CodeCompanion chats with Claude through the login; a Mason package that `<Leader>As` offers to install (lua/user/ai/chat.lua) |
| `srt`, `env`, `rg` | the CodeCompanion chat's tools (lua/user/ai/sandbox/checks.lua): a command runs under `srt` and, through `env`, without the variables that are named like secrets, or not at all; `rg` lists what a search would read |
| `secret-tool` | API keys in the system keyring; without it a key lasts for the session (lua/user/ai/keys.lua) |
| `jupytext` | .ipynb notebooks (lua/plugins/jupytext.lua) |
| kitty, ImageMagick, and the Python packages pynvim, jupyter_client and ipykernel | Jupyter cells and their plots (lua/plugins/jupyter.lua) |
| `node` | the debug adapters for JavaScript and Lua (lua/plugins/dap.lua) |
| `rustup` | finding the rust-analyzer of the active toolchain (lua/plugins/rust.lua) |
| `cmark-gfm` | the Markdown preview on `<Leader>gm`; the Arch and Artix package of that name (lua/user/markdown_preview/init.lua) |
| `xdg-open` | `vim.ui.open`: the page of the Markdown preview (lua/user/markdown_preview/init.lua) and the links in the Claude Code window (lua/user/ai/claude_code.lua) |

## Layout

| Path | What is there |
|---|---|
| init.lua | Clones lazy.nvim on the first start, then runs lua/lazy_setup.lua and lua/polish.lua |
| lua/lazy_setup.lua | lazy.nvim's setup: AstroNvim v6, then lua/community.lua, then lua/plugins/ |
| lua/community.lua | The AstroCommunity modules that are imported: language packs, neotest, CodeCompanion, Diffview |
| lua/plugins/ | One spec file per plugin or topic: what this configuration changes in AstroNvim's and the community's plugins, and the plugins it adds |
| lua/polish.lua | Plain Lua that runs after the plugins are set up |
| lua/user/ | This configuration's own modules: Git from the file tree (git.lua, git_prompts.lua, git_commit.lua), Jupyter cells (jupyter.lua), two helpers for windows and keys, ai/ and markdown_preview/ |
| lua/user/ai/ | The AI actions, the chat and its tool sandbox: [docs/ai-modules.md](docs/ai-modules.md) is the map |
| lua/user/markdown_preview/ | The Markdown preview of `<Leader>gm`: "Markdown preview" says what each module does, and "Licence" where github-markdown-dark.css and emoji.json come from |
| srt-ai.json | The rules of the tool sandbox: what the chat's commands and file tools may read and write |
| ai-rules-local.md, ai-rules-cloud.md | Optional, and made from `<Leader>AS`: the instructions that go along with every chat (lua/user/ai/chat.lua) |
| tests/ | run.sh, the shared harness.lua, and one Lua file per test |
| docs/ | The documents listed under "Documentation" |
| lazy-lock.json | The commit of every plugin, as lazy.nvim installed it |
| .stylua.toml, selene.toml, neovim.yml, .luarc.json | The settings of stylua, of selene (neovim.yml declares the `vim` global) and of lua-language-server |
| .gitignore | Keeps nvim.log and, at the root, the names srt denies to commands (.bashrc, .claude and the like) out of the repository |

## Markdown preview

`<Leader>gm` in a Markdown buffer opens a page in the default browser that shows the buffer as github.com would
show it, in GitHub's dark theme. Only Markdown buffers have the key (lua/plugins/markdown.lua). The page shows the
buffer's text as it is, unsaved changes included. Each press writes a new page into Neovim's temporary directory,
which is gone when Neovim exits, and opens it with `vim.ui.open`. What goes wrong is said in a notification titled
"Markdown preview": an error when `cmark-gfm` is missing, fails or does not finish within 10 s, or when nothing
opens the page, and a warning that says why when the colouring of code fails.

The page is made on this machine, by lua/user/markdown_preview/. `cmark-gfm`, the public release of GitHub's
parser, writes the HTML (init.lua). html.lua keeps of it only the tags, attributes and addresses that it lists,
and writes the HTML anew. github.lua then adds what github.com adds: an id on each heading, links into the page
that work whatever their case, task lists, the five alert boxes (`> [!NOTE]` and the like) and the emoji of a name
such as `:tada:`. code.lua colours fenced code in the colour classes of GitHub's stylesheet, with the treesitter
parsers of a second Neovim: nothing inside a Neovim can stop a parser, and a fault in one ends the Neovim it runs
in. That Neovim, started only when a fence names a language, runs colour.lua without configuration and with the
editor's `runtimepath`, so it finds the same parsers and queries, and it gets the same 10 s. page.lua puts around
the result that stylesheet, the rules that github.com's own page has besides it (measured there on 2026-11-25),
and a content security policy.

What a page shows differently from github.com:

- A remote image shows as its alt text, and a `<picture>` shows only its `<img>`, without the variants for dark
  and light.
- An address of a local file is left out, in a link and in an image, when a part of its path ends in .desktop:
  Firefox reads such a file as a link, and goes to the address written in it.
- Maths and Mermaid diagrams stay source text.
- An uploaded video and a permalink to code are plain links.
- The colours of code are close, not exact: about nine characters in ten had GitHub's colour when it was measured.
- A code block has no colours when its language has no installed parser or treesitter gives an error for it, and
  no block has any when the second Neovim gives no answer.
- A heading has no link icon, a code block no copy button, and the page no frame of the repository around it.
- A relative link opens the local file. An address that starts with `/` leads to the root of the file system, not
  of the repository.
- A reference to an issue (`#123`) is not a link.
- A named character reference in an attribute of raw HTML (`alt="caf&eacute;"`) shows as it is written.
- A task list inside a quote shows its `[ ]` as text, not as a box.

Nothing of the text leaves the machine, and the page asks no other machine for anything. An image with a remote
address is left out, and `srcset` and `<source>` are dropped. An image with a relative address is read from the
directory of the Markdown file. The page's content security policy allows no script, frame or form, no style but
the page's own, no image but a local file, and no `<base>` but one that names a file. The comment on addresses in
html.lua says what to change, there and in page.lua, to allow remote images.

What the page does not prevent:

- A link leads where its address says when you click it, to another machine if it names one, and the text of a
  link can say something else than its address.
- A relative link opens whatever local file it names, a .desktop file excepted, as the browser treats a file of
  that kind. An .html or .svg file runs its own script there, which can learn its own path, find out which files
  exist and use the network.
- An image can be any local file that its address names, and a symbolic link in a repository is followed. A
  symbolic link to a .desktop file under another name is one case: only the page's policy keeps the picture from
  the address written in that file, and a click on a link that names it leads there.
- The installed treesitter parsers read the code in a second Neovim that has your rights and is no sandbox: it
  keeps a parser that hangs or aborts from the editor, and nothing else.
- The page is a file that holds the buffer's text, unsaved changes included, until Neovim exits, and it stays in
  the temporary directory after a crash of Neovim.

## Tests and linters

```sh
tests/run.sh                      # every test
tests/run.sh ai_sandbox git_keys  # the tests named: a file in tests/, without .lua
~/.local/share/nvim/mason/bin/stylua --check .
~/.local/share/nvim/mason/bin/selene .
```

tests/run.sh prints the result of each test. It exits with 0, with 1 when a test failed, and with 2 when it could
not run them. Before you run a test or add one:

- The directory of the tree must be named nvim: the tests that run the whole configuration set `$XDG_CONFIG_HOME`
  to its parent. A clone or a work tree anywhere else is fine as long as its last component is nvim.
- tests/run.sh gives each test of the whole configuration data, state and cache directories of its own. The data
  directory has links to your plugins, tools and parsers (~/.local/share/nvim), so the plugins must be installed
  there. The header of tests/run.sh says what still lands in your directories.
- A Neovim started without tests/run.sh, only to check something, has your data directory, and AstroNvim replaces
  the sessions saved there when it exits. Call `whole_config()` of tests/harness.lua first: it switches that off.
- A new test file must be in one of the two lists at the top of tests/run.sh, which otherwise stops with 2. The
  header of tests/harness.lua shows how a test starts and ends. A test that makes no check fails.
- No test reaches a model, a provider, the keyring, the real `srt` or the real `claude`: they are stand-ins, and
  tests/harness.lua fails a test that starts `secret-tool` or `curl` with `vim.system`. The header of a test
  file says what it covers and what is left to check by hand.
- Run `tests/run.sh ai_sandbox ai_sandbox_chat` before you keep an update of CodeCompanion in lazy-lock.json: the
  sandbox wraps functions that are not part of the plugin's API.
- tests/jupyter.lua needs `jupytext`.
- tests/markdown_preview.lua needs `cmark-gfm` and the treesitter parsers of lua, python, bash, json and markdown
  (with markdown_inline). It starts no browser, but the second Neovim that colours code. Run it after an update of
  `cmark-gfm`, or of those parsers or their queries: the pages are made of the HTML that `cmark-gfm` writes, and
  the colours of code are the parsers'.
- stylua and selene are Mason's, and are not on `$PATH` outside Neovim. Run both from the root of the tree: from
  another directory selene does not find selene.toml and reports `vim` as undefined.

## Licence

GNU General Public License, version 3: see [LICENSE](LICENSE).

Three parts of lua/user/markdown_preview/ come from elsewhere:

- github-markdown-dark.css is github-markdown-css 5.9.0, unmodified, under the MIT licence:
  [github-markdown-dark.css.license](lua/user/markdown_preview/github-markdown-dark.css.license) is beside it.
- The icons of the five alert boxes, in github.lua, are paths from GitHub's Octicons, under the MIT licence:
  [octicons.license](lua/user/markdown_preview/octicons.license) is beside github.lua.
- emoji.json has the names that GitHub's `GET /emojis` listed on 2026-11-25, but for GitHub's own pictures
  (`:octocat:`), each with the characters that Unicode's list of emoji gives for it.
=======
A personal Neovim configuration built on [AstroNvim](https://github.com/AstroNvim/AstroNvim) v6, with lazy.nvim
managing the plugins. It has one user. This README is for that user and for an AI agent that works on the
repository: what the configuration needs, where things are, and how to check a change.

On top of AstroNvim it has language packs from AstroCommunity, Git that is changed only from the file tree,
debugging with nvim-dap-view, Jupyter cells in Python files, a preview of a Markdown buffer as github.com would
show it (`<Leader>gm`, see "Markdown preview"), LeetCode with its actions on `<Leader>L` and a sign-in that takes
the session of LibreWolf or Firefox (`:Leet`, see "LeetCode"), and AI on `<Leader>A`: actions and a chat with a
local model, Claude or another provider, with the chat's tools in a sandbox. which-key shows the keys, and the
header of each file in lua/plugins/ says what that file changes.

## Install

```sh
git clone https://github.com/sud0t/AstroNvimTemplate.git ~/.config/nvim
nvim
```

Move an existing ~/.config/nvim, ~/.local/share/nvim, ~/.local/state/nvim and ~/.cache/nvim out of the way first.
The first start clones lazy.nvim (init.lua), which installs the plugins at the commits in lazy-lock.json. Mason
then installs the language servers, formatters and debug adapters.

## Requirements

The tests pass on Neovim 0.12.6. AstroNvim v6, which lua/lazy_setup.lua pins, refuses a Neovim older than 0.11.
The cursors of `<M-j>`/`<M-k>` (lua/plugins/multicursor.lua) are Neovim's own, which it has from 0.13 on.
Linux is assumed: lua/plugins/toggleterm.lua and lua/user/ai/claude_code.lua read /proc. The first start needs
`git`; every other program is needed only by the feature named.

| Program | What calls it |
|---|---|
| `git` | lazy.nvim's first start (init.lua); the file tree's Git keys and the commit window (lua/user/git.lua, lua/user/git_commit.lua) |
| `curl` | every AI request (lua/user/ai/stream.lua), and every request of leetcode.nvim, which sends them through plenary.nvim (lua/plugins/leetcode.lua) |
| Ollama on localhost:11434 | the local model `qwen3:4b-instruct` of the AI actions and the chat (lua/user/ai/ollama.lua), and `qwen2.5-coder:1.5b-base` of the ghost-text completion (lua/plugins/minuet.lua) |
| `claude` (Claude Code) | Claude through its login: `<Leader>AC` (lua/user/ai/claude_code.lua) and the AI actions (lua/user/ai/claude.lua) |
| `claude-agent-acp` | CodeCompanion chats with Claude through the login; a Mason package that `<Leader>As` offers to install (lua/user/ai/chat.lua) |
| `srt`, `env`, `rg` | the CodeCompanion chat's tools (lua/user/ai/sandbox/checks.lua): a command runs under `srt` and, through `env`, without the variables that are named like secrets, or not at all; `rg` lists what a search would read |
| `secret-tool` | API keys in the system keyring; without it a key lasts for the session (lua/user/ai/keys.lua) |
| `jupytext` | .ipynb notebooks (lua/plugins/jupytext.lua) |
| kitty, ImageMagick, and the Python packages pynvim, jupyter_client and ipykernel | Jupyter cells and their plots (lua/plugins/jupyter.lua) |
| `node` | the debug adapters for JavaScript and Lua (lua/plugins/dap.lua) |
| `rustup` | finding the rust-analyzer of the active toolchain (lua/plugins/rust.lua) |
| `cmark-gfm` | the Markdown preview on `<Leader>gm`; the Arch and Artix package of that name (lua/user/markdown_preview/init.lua) |
| `sqlite3` | signing in to LeetCode from the browser: it reads the cookies from a copy of the browser's cookie database (lua/user/leetcode/firefox_cookies.lua) |
| `xdg-open` | `vim.ui.open`: the page of the Markdown preview (lua/user/markdown_preview/init.lua), the LeetCode login page (lua/user/leetcode/init.lua), a LeetCode problem's pages (lua/user/leetcode/pages.lua) and the links in the Claude Code window (lua/user/ai/claude_code.lua) |

## Layout

| Path | What is there |
|---|---|
| init.lua | Clones lazy.nvim on the first start, then runs lua/lazy_setup.lua and lua/polish.lua |
| lua/lazy_setup.lua | lazy.nvim's setup: AstroNvim v6, then lua/community.lua, then lua/plugins/ |
| lua/community.lua | The AstroCommunity modules that are imported: language packs, neotest, CodeCompanion, Diffview |
| lua/plugins/ | One spec file per plugin or topic: what this configuration changes in AstroNvim's and the community's plugins, and the plugins it adds |
| lua/polish.lua | Plain Lua that runs after the plugins are set up |
| lua/user/ | This configuration's own modules: Git from the file tree (git.lua, git_prompts.lua, git_commit.lua), Jupyter cells (jupyter.lua), signature help on `<Leader>lh`, and its ghost text, which `<Leader>uG` switches with the inlay hints (signature_help.lua, signature_ghost.lua), two helpers for windows and keys, ai/, leetcode/ and markdown_preview/ |
| lua/user/ai/ | The AI actions, the chat and its tool sandbox: [docs/ai-modules.md](docs/ai-modules.md) is the map |
| lua/user/leetcode/ | What this configuration adds to leetcode.nvim: the sign-in with the session of LibreWolf or Firefox, the `<Leader>L` keys and the keys hidden in LeetCode's buffers, saving solutions, `:Leet exit`, the texts of failed requests, the browser pages and the files for Python's language tools: "Where the LeetCode code is" says what each module does |
| lua/user/markdown_preview/ | The Markdown preview of `<Leader>gm`: "Markdown preview" says what each module does, and "Licence" where github-markdown-dark.css and emoji.json come from |
| srt-ai.json | The rules of the tool sandbox: what the chat's commands and file tools may read and write |
| ai-rules-local.md, ai-rules-cloud.md | Optional, and made from `<Leader>AS`: the instructions that go along with every chat (lua/user/ai/chat.lua) |
| tests/ | run.sh, the shared harness.lua, leetcode_stub.lua (the LeetCode tests' stand-in for LeetCode), and one Lua file per test |
| docs/ | The documents listed under "Documentation" |
| lazy-lock.json | The commit of every plugin, as lazy.nvim installed it |
| .stylua.toml, selene.toml, neovim.yml, .luarc.json | The settings of stylua, of selene (neovim.yml declares the `vim` global) and of lua-language-server |
| .gitignore | Keeps nvim.log and, at the root, the names srt denies to commands (.bashrc, .claude and the like) out of the repository |

## Markdown preview

`<Leader>gm` in a Markdown buffer opens a page in the default browser that shows the buffer as github.com would
show it, in GitHub's dark theme. Only Markdown buffers have the key (lua/plugins/markdown.lua). The page shows the
buffer's text as it is, unsaved changes included. Each press writes a new page into Neovim's temporary directory,
which is gone when Neovim exits, and opens it with `vim.ui.open`. What goes wrong is said in a notification titled
"Markdown preview": an error when `cmark-gfm` is missing, fails or does not finish within 10 s, or when nothing
opens the page, and a warning that says why when the colouring of code fails.

The page is made on this machine, by lua/user/markdown_preview/. `cmark-gfm`, the public release of GitHub's
parser, writes the HTML (init.lua). html.lua keeps of it only the tags, attributes and addresses that it lists,
and writes the HTML anew. github.lua then adds what github.com adds: an id on each heading, links into the page
that work whatever their case, task lists, the five alert boxes (`> [!NOTE]` and the like) and the emoji of a name
such as `:tada:`. code.lua colours fenced code in the colour classes of GitHub's stylesheet, with the treesitter
parsers of a second Neovim: nothing inside a Neovim can stop a parser, and a fault in one ends the Neovim it runs
in. That Neovim, started only when a fence names a language, runs colour.lua without configuration and with the
editor's `runtimepath`, so it finds the same parsers and queries, and it gets the same 10 s. page.lua puts around
the result that stylesheet, the rules that github.com's own page has besides it (measured there on 2026-11-25),
and a content security policy.

What a page shows differently from github.com:

- A remote image shows as its alt text, and a `<picture>` shows only its `<img>`, without the variants for dark
  and light.
- An address of a local file is left out, in a link and in an image, when a part of its path ends in .desktop:
  Firefox reads such a file as a link, and goes to the address written in it.
- Maths and Mermaid diagrams stay source text.
- An uploaded video and a permalink to code are plain links.
- The colours of code are close, not exact: about nine characters in ten had GitHub's colour when it was measured.
- A code block has no colours when its language has no installed parser or treesitter gives an error for it, and
  no block has any when the second Neovim gives no answer.
- A heading has no link icon, a code block no copy button, and the page no frame of the repository around it.
- A relative link opens the local file. An address that starts with `/` leads to the root of the file system, not
  of the repository.
- A reference to an issue (`#123`) is not a link.
- A named character reference in an attribute of raw HTML (`alt="caf&eacute;"`) shows as it is written.
- A task list inside a quote shows its `[ ]` as text, not as a box.

Nothing of the text leaves the machine, and the page asks no other machine for anything. An image with a remote
address is left out, and `srcset` and `<source>` are dropped. An image with a relative address is read from the
directory of the Markdown file. The page's content security policy allows no script, frame or form, no style but
the page's own, no image but a local file, and no `<base>` but one that names a file. The comment on addresses in
html.lua says what to change, there and in page.lua, to allow remote images.

What the page does not prevent:

- A link leads where its address says when you click it, to another machine if it names one, and the text of a
  link can say something else than its address.
- A relative link opens whatever local file it names, a .desktop file excepted, as the browser treats a file of
  that kind. An .html or .svg file runs its own script there, which can learn its own path, find out which files
  exist and use the network.
- An image can be any local file that its address names, and a symbolic link in a repository is followed. A
  symbolic link to a .desktop file under another name is one case: only the page's policy keeps the picture from
  the address written in that file, and a click on a link that names it leads there.
- The installed treesitter parsers read the code in a second Neovim that has your rights and is no sandbox: it
  keeps a parser that hangs or aborts from the editor, and nothing else.
- The page is a file that holds the buffer's text, unsaved changes included, until Neovim exits, and it stays in
  the temporary directory after a crash of Neovim.

## LeetCode

`:Leet` opens LeetCode in Neovim, through leetcode.nvim, which lua/plugins/leetcode.lua loads only when the
command runs. The entry "LeetCode" of the dashboard, on `c`, runs it (lua/plugins/snacks.lua), and so does
`nvim +Leet`. In LeetCode you pick a problem, read its description, write the solution in a file, and run and
submit it from Neovim; the problem's other pages on the website open in the browser.

### Starting and leaving LeetCode

`:Leet` opens LeetCode's menu in a tab of its own, beside whatever is open: no buffer is replaced or closed, a
modified one included. Each problem you open gets a tab of its own as well, with its solution and its description,
and its console on `<Leader>Lc`. While LeetCode is open, Neovim's working directory is the solutions directory,
~/.local/share/nvim/leetcode, where leetcode.nvim keeps one file per problem and language.

`:Leet exit`, or Exit in the menu (`qa`), closes the problems and LeetCode's tabs and returns to the tab `:Leet`
was run from, with the working directory it had. When that tab has been closed, it goes to another tab outside
LeetCode, and when none is left, to the dashboard in a new tab. Neither quits Neovim (lua/user/leetcode/exit.lua).
Modified solutions are written before they close (see "Closing a problem and saving its solution"), and the keys
hidden in LeetCode's buffers come back.

### Signing in from the browser

The page of `:Leet` for a signed-out user has a first button, "Sign in (By Browser)", on `b`, and
`:Leet cookie browser` does the same, also when you are signed in, to take the session again after the one Neovim
holds has expired. Either takes the LeetCode session from the cookies of LibreWolf or Firefox. Nothing reads the
browser unless you press the button or run the command. The plugin's own button "Sign in (By Cookie)", on `s`,
takes a cookie that you paste.

The sign-in is made by lua/user/leetcode/. firefox_cookies.lua looks in ~/.config/librewolf/librewolf,
~/.librewolf, ~/.config/mozilla/firefox and ~/.mozilla/firefox, at each directory in them that has a
`cookies.sqlite`. It copies that file, and its `-wal` and `-journal` files when they exist, into a new directory
that only you can enter (mode 0700): in `$XDG_RUNTIME_DIR` when that is set, otherwise in Neovim's temporary
directory. The browser locks the live database and keeps its newest rows in the `-wal` file, so SQLite never opens
the live database, and nothing is written inside a profile. The `sqlite3` program reads the cookies `csrftoken`
and `LEETCODE_SESSION` of leetcode.com from the copy, and the copy is deleted when it has been read or the read
has failed. session.lua then takes, of all the profiles, the newest `LEETCODE_SESSION` that has not expired, with
the newest `csrftoken` of its profile that has not expired.

With a session, init.lua stores it in leetcode.nvim's cookie file (~/.cache/nvim/leetcode/cookie), has the plugin
check it with LeetCode in the background, for 20 s at most, and opens the menu. A notification titled
"LeetCode sign-in" names the account and the browser profile, so that a session of another account than the one
you meant is seen. Without one, it opens https://leetcode.com/accounts/login/ with `vim.ui.open` and reads the
cookies again every 2 s, for up to 3 minutes or until a session appears. To stop waiting, press `b` again or run
`:Leet cookie browser` again; `:Leet exit` stops it too, without a message. While LeetCode checks a session, a
press stops nothing: the check ends by itself. A session that LeetCode refuses is not taken again: the sign-in
page comes back, and the login page opens, unless the sign-in is already waiting, when it stops with a message.
When no profile has a cookie database or none can be read, when `sqlite3` is missing, or when the cookie has
characters that a cookie cannot have, no page opens: the notification says so and points to "Sign in (By Cookie)".
No notification holds a cookie value.

What the sign-in cannot do:

- A sign-in made in a container tab or in a private window cannot be read: the cookies of a container tab are
  marked with the container, and a private window keeps its cookies off disk. The login page opens with a note to
  use a normal window, and a wait that finds nothing ends after 3 minutes with a message that asks for one too.
- The login page opens in the default browser, so it helps only when that is LibreWolf or Firefox, the two whose
  profiles are read. With another default, sign in in one of them, or paste a cookie.
- Only a cookie database of schema version 17 is read; with another, the message names the version that it found.
- LibreWolf clears its cookies when it closes, by default, so its session can be read only until then. Neovim
  keeps its own copy in its cookie file meanwhile. An exception for leetcode.com in LibreWolf's cookie settings
  keeps the session across restarts of LibreWolf.

Who can see the session:

- The session is in the browser's profile already, unencrypted.
- The copy of the whole cookie database, with the cookies of every site, exists for the time `sqlite3` takes to
  read it, in the private directory. A crash of Neovim at that moment leaves it there: as a directory
  `nvim-leetcode-` and six more characters in `$XDG_RUNTIME_DIR`, or as a `cookies.sqlite` in Neovim's temporary
  directory.
- The cookie file has mode 0600, in a directory of mode 0700 that the plugin makes. A file that the paste prompt
  makes has mode 0644 under the usual umask until `:Leet` starts again, which narrows an existing cookie file to
  0600 each time.
- leetcode.nvim puts the cookie on `curl`'s command line in every request, where the other users of the machine
  can read it through /proc. The sign-in from the browser does not change that.

### The `<Leader>L` keys

LeetCode's actions are on `<Leader>L` ("LeetCode" in which-key), in normal mode, in LeetCode's buffers only and
only while LeetCode is open. A problem's buffers are its solution and leetcode.nvim's buffers of that problem: the
description, the console and the info window.

| Key | What it does | Where |
|---|---|---|
| `<Leader>Lr` | Run against the testcases (`:Leet run`) | a problem's buffers |
| `<Leader>Ls` | Submit (`:Leet submit`) | a problem's buffers |
| `<Leader>Lc` | Console: the testcases and the result (`:Leet console`) | a problem's buffers |
| `<Leader>Ld` | Description (`:Leet desc`) | a problem's buffers |
| `<Leader>LD` | Description stats (`:Leet desc stats`) | a problem's buffers |
| `<Leader>Li` | Hints, topics, similar problems (`:Leet info`) | a problem's buffers |
| `<Leader>Ll` | Language of the solution (`:Leet lang`) | a problem's buffers |
| `<Leader>Ly` | Copy the code between `@leet start` and `@leet end`, to the system clipboard (`:Leet yank`) | a problem's buffers |
| `<Leader>LH` | Code of the last submission, in place of the solution's (`:Leet last_submit`) | a problem's buffers |
| `<Leader>LR` | Reset the code to LeetCode's template, after a question (`:Leet reset`) | a problem's buffers |
| `<Leader>Lo` | Open the problem's page in the browser | a problem's buffers |
| `<Leader>LO` | Open a page of the problem in the browser: Problem, Editorial, Solutions or Submissions | a problem's buffers |
| `<Leader>Lp` | Problem list (`:Leet list`) | a problem's buffers and the menu |
| `<Leader>LP` | Random problem (`:Leet random`) | a problem's buffers and the menu |
| `<Leader>Lq` | Question of the day (`:Leet daily`) | a problem's buffers and the menu |
| `<Leader>Lm` | Menu (`:Leet menu`) | a problem's buffers and the menu |
| `<Leader>x` | Close the problem (see "Closing a problem and saving its solution") | the solution |

`:Leet exit` and `:Leet inject` have no key. The table is `KEYS` in lua/user/leetcode/keys.lua, and the messages
that name a key take it from there.

### Keys hidden in LeetCode buffers

In LeetCode's buffers the `<Leader>` keys that have no use there, or that would harm the problem's layout, are
hidden, in normal and visual mode: a hidden key does nothing in that buffer, and which-key leaves it out, as it
does a group with no key left. What is hidden depends on the kind of buffer (lua/user/leetcode/keys.lua):

- In a problem's solution: the groups `g` (Git), `p` (plugins and Mason), `T` (tests), `W`, `S` (sessions), `b`
  (buffers) and `j` (Jupyter, in a Python file), and the keys `X` (force close buffer), `q` (quit window), `fg`
  (find Git files), `fp` (find projects), `rE` (extract function to file), `Ac` (the AI's commit message), `uA`
  (rooter autochdir) and `tn` (Node terminal). Every other key stays, the debugger's `<Leader>d` and F5 to F11
  among them, and `<Leader>x` closes the problem. which-key on `<Leader>` lists `/ A L c d f h l r t u w x z`.
- In the description, the console, the info window and the menu: every `<Leader>` key outside the groups `f`
  (find), `h` (Hop), `u` (toggles), `w` (wrap), `t` (terminal), `A` (AI), `d` (debugger) and `L`, and of those
  `fg`, `fp`, `uA`, `tn`, `Ai`, `AR` and `Ac`. leetcode.nvim's own keys in these buffers, which have no
  `<Leader>`, stay. which-key on `<Leader>` lists `A L d f h t u w`.

The keys are hidden again at every entry into such a buffer, so a key made later is hidden at the next entry.
They come back when LeetCode is left (`:Leet exit`, or Exit in the menu). A solution file shown outside
LeetCode's tabs is no LeetCode buffer and has its usual keys: a file opened from the file tree, or the solution of
the language you left with `:Leet lang` shown in a tab of its own.

### Closing a problem and saving its solution

`<Leader>x` in a solution closes its problem: Neovim closes the solution, and leetcode.nvim the rest of the
problem. When the solution has unsaved edits, Neovim asks first: Yes writes them, No closes the problem and leaves
the file as it was, and Cancel closes nothing. In a solution this `<Leader>x` takes the place of the usual one,
whose switch to another buffer fails in the solution's window (`winfixbuf`).

A solution with unsaved edits is written when its window closes, before leetcode.nvim deletes its buffer: after
`:q`, `:close`, `:tabclose`, `:Leet exit`, Exit in the menu, and `:Leet lang` for the solution of the language you
leave. `:bdelete!` writes it too. It is not written:

- after `:q!`;
- after No to `<Leader>x`'s question;
- when the solution file is shown only outside LeetCode's tabs;
- when Neovim quits: Neovim's own check for unsaved changes applies then, as for any file.

The write runs no autocommands, so nothing formats the file as it is written. Neovim's usual questions before a
write still come: for a file that another Neovim changed meanwhile (W12), and for a read-only file. A write that
fails is reported in an error notification that names the file and says whether the edits are lost with the
buffer or stay in it, unsaved. `<Leader>LR` (reset) and `<Leader>LH` (the last submission) change the code as an
edit does, so closing the problem afterwards writes the replaced code. AstroNvim keeps an undo file ('undofile'),
and the write keeps it: after you reopen the problem, `u` goes back through the edits made before the close, a
reset among them. lua/user/leetcode/solutions.lua does the writing, the closing and the reset.

`<Leader>LR` asks before it resets the code to LeetCode's template, with No first; `u` undoes the reset.

Reopening a problem, from the problem list (`<Leader>Lp`) for instance, opens its solution file as you left it,
an accepted problem's too: lua/plugins/leetcode.lua sets leetcode.nvim's `editor.reset_previous_code` to `false`,
which would otherwise put LeetCode's template in place of an accepted problem's code.

### When a run or a submission fails

When a run (`<Leader>Lr`) or a submission (`<Leader>Ls`) fails, its notification says why, in a fixed text that
holds nothing LeetCode sent and never the session cookie (lua/user/leetcode/errors.lua). What the text says, and
what to do:

| The text says | What to do |
|---|---|
| LeetCode did not accept the session (HTTP 401) | Sign in again: `:Leet cookie browser` |
| LeetCode refused the request's CSRF token (HTTP 499, or 403) | Sign in again: `:Leet cookie browser` |
| Cloudflare asked for a browser check (HTTP 403), which Neovim cannot pass; the session may be fine | Try again later, or submit in the browser |
| Cloudflare blocked the request (HTTP 403) | Try again later, or submit in the browser: signing in again does not help |
| LeetCode or Cloudflare refused the request (HTTP 403) | Sign in again; if that does not help, submit in the browser |
| For a run or a submission, leetcode.nvim's own warning that you ran code too soon; for another request, that LeetCode asks to slow down (HTTP 429) | Wait a little before the next one |
| LeetCode had a server error (HTTP 500 or above) | Try again later |
| LeetCode refused the request, with another HTTP status | Nothing specific: the status says what LeetCode refused |
| LeetCode's answer was not what leetcode.nvim expects, maybe a Cloudflare page | Try again later, or open the problem's page (`<Leader>Lo`) |
| Could not reach LeetCode, with the cause and curl's exit code: no network or no name resolution, the connection refused, the TLS handshake failed or the certificate not trusted, no answer in time, the connection closed or broken off, an HTTP/2 error | Check the network, then run again |
| leetcode.nvim could not start its request, or the request failed before it had an answer | Try again |

To submit in the browser, `<Leader>Ly` copies the code and `<Leader>Lo` opens the problem's page: paste the code
into the website's editor and submit it there. The texts that suggest the browser name both keys.

A run, a submission and each check of their verdict have 30 s: then curl gives up, and the text says that no
answer came in time. A submission is never sent again by itself, while leetcode.nvim sends other requests up to
five more times after a server error. When a submission meets a server error, or a connection that failed after
the submission was sent (no answer in time, the connection closed or broken off, an HTTP/2 error), the text adds
that it may still have been recorded: open Submissions (`<Leader>LO`) and look before you submit again.

Whatever fails, the runner is free again afterwards: the next `<Leader>Lr` goes out, without leetcode.nvim's
"Runner is busy". The check of a session at the sign-in names the same causes.

### The problem's pages in the browser

`<Leader>Lo` opens the current tab's problem on LeetCode's website, in the default browser (`vim.ui.open`).
`<Leader>LO` asks which page to open: Problem, Editorial, Solutions or Submissions. Neither sends a request to
LeetCode, so both work signed out too: the addresses are made from leetcode.nvim's own link of the problem
(lua/user/leetcode/pages.lua). Only a link of the form `https://leetcode.com/problems/<slug>/`, with a slug of
letters, digits and hyphens, is opened; for any other, a warning says so and nothing opens. In a tab without a
problem, a warning says that no problem is open there. The Editorial, Solutions and Submissions pages add
`editorial/`, `solutions/` and `submissions/` to the problem's address: that these are LeetCode's addresses is not
checked by the tests (see "Checks by hand").

### Python solutions

New problems open in Python 3 (leetcode.nvim's `python3`; `<Leader>Ll` picks another language), and a new
Python 3 solution has no import block. The block that leetcode.nvim puts above `@leet start` by default
(`from typing import *` and many more) is never submitted and serves only the language tools. Instead, at each
`:Leet`, lua/user/leetcode/python.lua writes three files into the solutions directory,
~/.local/share/nvim/leetcode, beside the solutions:

- `leetcode_prelude.py`: the names LeetCode's Python 3 defines before a solution runs, from
  lua/user/leetcode/prelude.py: the imports of leetcode.nvim's block, in its order, and the classes `ListNode` and
  `TreeNode`.
- `__builtins__.pyi`: basedpyright reads it as part of the builtins of every Python file in that directory, and
  it takes every name of `leetcode_prelude.py`. basedpyright still reports a name that is really undefined.
- `.ruff.toml`: turns off ruff's F821 (undefined name) in that directory, as ruff cannot know those names.

Each file starts with a line that says that this configuration wrote it and that changes to it are overwritten at
`:Leet`; a file that is already as it should be is not written again. A file of one of those names that this
configuration did not write, cannot read, or that is no regular file (a symbolic link, say) is left as it is, with
a warning that basedpyright and ruff may flag LeetCode's names. The files stay after `:Leet exit`, for solutions
edited without LeetCode.

A Python solution file that has an import block keeps it until you rebuild it: open the problem, run
`:Leet inject` in its solution, and write it (`:w`, or close the problem). `:Leet inject` keeps the code between
`@leet start` and `@leet end` and rebuilds the rest of the file without imports: anything else outside those two
lines goes.

### The look of the description

The description and leetcode.nvim's other text look closer to the website (`theme` in lua/plugins/leetcode.lua):
body text and superscripts are in the window's own text colour instead of leetcode.nvim's grey, "Example 1:",
"Constraints:", "Input:" and "Follow-up:" are bold instead of coloured, and inline code is on a faint box, in
ColorColumn's background. Bold and italic text have Normal's colour; the difficulty colours and the other colours
are leetcode.nvim's. For what Neovim cannot show as the website does, `<Leader>Lo` opens the problem's page.

### Sessions while LeetCode is open

While LeetCode is open, its solutions directory is Neovim's working directory, and AstroNvim saves no session
there: lua/plugins/leetcode.lua adds the directory to AstroNvim's `sessions.ignore.dirs`, because a session would
reopen the solution files without their problems. So quitting Neovim with LeetCode open saves neither the "Last
Session" nor the directory's session for that Neovim: the dashboard's Last Session stays the one from before, and
the other tabs of that Neovim are not saved either. Leave LeetCode with `:Leet exit` before you quit to have them
saved. The session keys, `<Leader>S`, are hidden in LeetCode's buffers.

### Not there yet

These are planned, not built:

- A list of the problems opened before, to reopen them as LeetCode problems, and a "Last Session" that reopens the
  problems of the last LeetCode session in one step. Until then the problem list (`<Leader>Lp`) reopens a problem
  with its solution as you left it; a solution file opened from the file tree opens as a plain file, without its
  problem and without the `<Leader>L` keys.
- A view of LeetCode's problems in the file tree.
- Submissions, the editorial and the community's solutions inside Neovim: `<Leader>LO` opens their pages in the
  browser.
- Running and debugging a solution on this machine.

### Where the LeetCode code is

- lua/plugins/leetcode.lua: leetcode.nvim's options, the modules that follow `:Leet` and `:Leet exit` (`PARTS`,
  each with an `on_enter` and an `on_leave`), and the solutions directory in AstroNvim's `sessions.ignore.dirs`.
- lua/user/leetcode/plugin.lua: every use of leetcode.nvim's internals (below).
- lua/user/leetcode/buffers.lua: which LeetCode buffer a buffer is (solution, pane or menu), and the solutions
  directory.
- lua/user/leetcode/keys.lua: the `<Leader>L` keys and the hidden keys of each kind of buffer;
  lua/user/hidden_keys.lua hides keys and puts them back.
- lua/user/leetcode/solutions.lua: writing a solution as its window closes, closing a problem, and the reset.
- lua/user/leetcode/exit.lua: where `:Leet exit` leaves you.
- lua/user/leetcode/errors.lua: the texts of failed requests.
- lua/user/leetcode/pages.lua: the problem's pages in the browser.
- lua/user/leetcode/python.lua and prelude.py: the files for basedpyright and ruff.
- lua/user/leetcode/init.lua, session.lua and firefox_cookies.lua: the sign-in from the browser.

lua/user/leetcode/plugin.lua is the only code that touches parts of leetcode.nvim that are not its API: for the
sign-in, the buttons of its sign-in page, its `:Leet cookie` commands, its cookie file, its check of a session with
LeetCode, its menu and its signed-in state; how it starts, always in a tab of its own; the guards on its requests;
and where its buffers, tabs and problems are and how it names solution files. Run
`tests/run.sh leetcode leetcode_problem leetcode_exit leetcode_python` before you keep an update of the plugin in
lazy-lock.json; an error that begins "leetcode.nvim changed:" comes from the same checks. After an update of
LibreWolf or Firefox, a message that names another schema version means that its cookie database has changed: the
comment on `SCHEMA` in lua/user/leetcode/firefox_cookies.lua says what to check in Firefox's source before another
version is added.

### Checks by hand

The tests use no real LeetCode, start no browser and cannot look at the screen. After a change to the LeetCode
modules or an update of leetcode.nvim, check by hand what their headers list:

- From the dashboard, `c` then `:Leet exit` shows the dashboard with its tabline and statusline; from a file,
  `:Leet exit` returns to the file and its working directory (tests/leetcode_exit.lua).
- The description beside the website: body text at normal contrast, bold headings, code on a faint box, the
  difficulty colours (tests/leetcode_problem.lua).
- A new problem opens in Python 3 (tests/leetcode_problem.lua), shows no diagnostic on `List`, `Optional` or
  `ListNode`, and flags a typo (tests/leetcode_python.lua).
- `:Leet inject` in a Python solution that has an import block removes the block (tests/leetcode_python.lua).
- `<Space>` in a solution, the description, the console and the menu lists the groups that "Keys hidden in
  LeetCode buffers" names (tests/leetcode_problem.lua).
- `<Leader>x` in a modified solution: No leaves the file as it was and closes the problem, and Cancel closes
  nothing (tests/leetcode_problem.lua).
- `<Leader>Lo`, and each page of `<Leader>LO`, opens the right page: the addresses of the Editorial, Solutions and
  Submissions pages (tests/leetcode_problem.lua).
- Quitting Neovim with LeetCode open keeps the dashboard's Last Session from before (tests/leetcode_problem.lua).
- With the network off, `:Leet run` says "Could not reach LeetCode", and with it back the next run goes out,
  without "Runner is busy" (tests/leetcode.lua).
- The sign-in with the real LibreWolf: the list in the header of tests/leetcode.lua. The tests read no real
  profile.

No test checks that nothing is written while Neovim quits: Neovim fires no BufHidden then, and a test cannot set
`v:exiting`.

## Tests and linters

```sh
tests/run.sh                      # every test
tests/run.sh ai_sandbox git_keys  # the tests named: a file in tests/, without .lua
~/.local/share/nvim/mason/bin/stylua --check .
~/.local/share/nvim/mason/bin/selene .
```

tests/run.sh prints the result of each test. It exits with 0, with 1 when a test failed, and with 2 when it could
not run them. Before you run a test or add one:

- The directory of the tree must be named nvim: the tests that run the whole configuration set `$XDG_CONFIG_HOME`
  to its parent. A clone or a work tree anywhere else is fine as long as its last component is nvim.
- tests/run.sh gives each test of the whole configuration data, state and cache directories of its own. The data
  directory has links to your plugins, tools and parsers (~/.local/share/nvim), so the plugins must be installed
  there. The header of tests/run.sh says what still lands in your directories.
- A Neovim started without tests/run.sh, only to check something, has your data directory, and AstroNvim replaces
  the sessions saved there when it exits. Call `whole_config()` of tests/harness.lua first: it switches that off.
- Every Lua file in tests/ must be in one of the lists at the top of tests/run.sh, which otherwise stops with 2: a
  test in `clean_tests` or `config_tests`, and a file that tests load, which run.sh does not run (harness.lua,
  leetcode_stub.lua), in `helpers`. The header of tests/harness.lua shows how a test starts and ends. A test that
  makes no check fails.
- No test reaches a model, a provider, the keyring, the real `srt` or the real `claude`: they are stand-ins, and
  tests/harness.lua fails a test that starts `secret-tool` or `curl` with `vim.system`. The header of a test
  file says what it covers and what is left to check by hand.
- Run `tests/run.sh ai_sandbox ai_sandbox_chat` before you keep an update of CodeCompanion in lazy-lock.json: the
  sandbox wraps functions that are not part of the plugin's API.
- Run `tests/run.sh leetcode leetcode_problem leetcode_exit leetcode_python` before you keep an update of
  leetcode.nvim in lazy-lock.json: lua/user/leetcode/plugin.lua uses parts of the plugin that are not its API.
  These tests start no browser and reach no network: tests/leetcode_stub.lua, which they share, stands in for
  LeetCode behind plenary.curl and serves one problem, Two Sum. Each refuses to run outside tests/run.sh, which
  gives it cache and data directories of its own: they write leetcode.nvim's cookie file and solution files.
- tests/leetcode.lua covers the sign-in from the browser, the guards on leetcode.nvim's requests (the text of
  every refusal, a submission sent once, a request that fails before an answer) and the dashboard's entry for
  `:Leet`. It needs `sqlite3`, and reads no real profile.
- tests/leetcode_problem.lua covers LeetCode with a problem open: the plugin's options, which LeetCode buffer a
  buffer is, the look of the description, sessions, the runner after a failed run or submission, the `<Leader>L`
  keys and the hidden keys of each kind of buffer, writing and closing solutions and the reset, the browser keys,
  and what `:Leet exit` leaves. Run it after an update of which-key or AstroNvim too: the hidden keys are those
  the configuration has.
- tests/leetcode_exit.lua covers where `:Leet` opens and where `:Leet exit` and the menu's Exit return, that the
  first `:Leet` of a Neovim installs the guards on leetcode.nvim's requests, and that the plugin's own start on
  VimEnter, which follows `nvim +Leet`, does nothing.
- tests/leetcode_python.lua covers the three files for Python's language tools and what basedpyright and ruff
  report on a solution with them and without them. It needs both from Mason, and starts no leetcode.nvim. Run it
  after an update of basedpyright, ruff or leetcode.nvim, or a change to the Python language server settings.
- tests/jupyter.lua needs `jupytext`.
- tests/multicursor.lua checks the cursors only in a Neovim that has them (0.13 and later): put one first in
  `PATH`. In an older Neovim it checks that the keys stay unmapped.
- tests/markdown_preview.lua needs `cmark-gfm` and the treesitter parsers of lua, python, bash, json and markdown
  (with markdown_inline). It starts no browser, but the second Neovim that colours code. Run it after an update of
  `cmark-gfm`, or of those parsers or their queries: the pages are made of the HTML that `cmark-gfm` writes, and
  the colours of code are the parsers'.
- stylua and selene are Mason's, and are not on `$PATH` outside Neovim. Run both from the root of the tree: from
  another directory selene does not find selene.toml and reports `vim` as undefined.

## Licence

GNU General Public License, version 3: see [LICENSE](LICENSE).

Three parts of lua/user/markdown_preview/ come from elsewhere:

- github-markdown-dark.css is github-markdown-css 5.9.0, unmodified, under the MIT licence:
  [github-markdown-dark.css.license](lua/user/markdown_preview/github-markdown-dark.css.license) is beside it.
- The icons of the five alert boxes, in github.lua, are paths from GitHub's Octicons, under the MIT licence:
  [octicons.license](lua/user/markdown_preview/octicons.license) is beside github.lua.
- emoji.json has the names that GitHub's `GET /emojis` listed on 2026-11-25, but for GitHub's own pictures
  (`:octocat:`), each with the characters that Unicode's list of emoji gives for it.
>>>>>>> f957a59 (Add signature help ghost text and use built-in multicursor)
