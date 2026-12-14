# Claude Code

The LazyVim `ai.claudecode` extra (`lazyvim.json`) adds
[claudecode.nvim](https://github.com/coder/claudecode.nvim). It speaks the same
protocol as the VS Code extension: Neovim runs a small WebSocket server, writes a
lock file in `~/.claude/ide/`, and Claude Code connects to it. Claude then sees
the current file and selection, and its edits open as a diff inside Neovim.

Needs the `claude` CLI on `PATH` (`~/.local/bin/claude`).

## Keys

| Keys         | Action                                                |
| ------------ | ----------------------------------------------------- |
| `<leader>ac` | Toggle Claude in a split terminal                     |
| `<leader>af` | Focus the Claude split                                |
| `<leader>ar` | Start with `--resume` (pick an old conversation)      |
| `<leader>aC` | Start with `--continue` (the last conversation)       |
| `<leader>ab` | Add the current buffer to the context (`@file`)       |
| `<leader>as` | Visual: send the selection. Explorer: add the file    |
| `<leader>aa` | Accept the proposed diff                              |
| `<leader>ad` | Reject the proposed diff                              |

## Reviewing edits

When Claude wants to change a file, a diff opens in a new tab (current file on
the left, proposal on the right). You can edit the proposal before accepting.
`<leader>aa` (or `:w` in the proposal) applies it; `<leader>ad` rejects it and
Claude is told so.

## Claude in another tmux pane

The server starts with Neovim, so a `claude` running elsewhere (another tmux
pane or window, same project directory) can attach to it: type `/ide` in Claude
and pick **Neovim**. Selections and diffs then work the same as in the split.

## Commands

`:ClaudeCode`, `:ClaudeCodeSend`, `:ClaudeCodeAdd <path> [start] [end]`,
`:ClaudeCodeTreeAdd`, `:ClaudeCodeDiffAccept`, `:ClaudeCodeDiffDeny`,
`:ClaudeCodeStatus`.

## Config

The extra lives in LazyVim; `lua/plugins/claudecode.lua` only adds `<leader>as`
for the Snacks explorer (the extra knows neo-tree/nvim-tree/oil only).
