-- render-markdown hides the rendered view of the line under the cursor
-- (anti-conceal), so moving through a table in normal mode kept breaking it into
-- raw pipes. Keep the rendered view in normal mode; insert mode is not in
-- render_modes (and `i` is left out of concealcursor), so it still shows the
-- real characters for editing.
--
-- Tables are not wrapped (pipe_table.wrap = false): a table wider than the window is otherwise
-- drawn as ONE block of virtual lines over hidden rows, which Neovim can't scroll through
-- (invisible cursor, the view jumps, gj skipping dozens of lines). cell = "raw" only swaps
-- the pipes, so wide rows wrap like plain text; use <leader>cp for a full preview.

return {
  {
    -- <leader>cp (LazyVim lang.markdown extra): open the preview as a Brave app window
    -- (no tabs or address bar), which Hyprland tiles next to the terminal, instead of a tab
    -- in the main browser window. Detached so it outlives Neovim.
    "iamcco/markdown-preview.nvim",
    init = function()
      vim.cmd([[
        function! MkdpOpenWindow(url) abort
          call jobstart([expand('~/.config/hypr/scripts/app.sh'), 'brave', '--new-window', '--app=' . a:url], #{detach: v:true})
        endfunction
      ]])
      vim.g.mkdp_browserfunc = "MkdpOpenWindow"
    end,
  },
  {
    "MeanderingProgrammer/render-markdown.nvim",
    opts = {
      anti_conceal = { enabled = false },
      -- the default thin border adds virtual lines that cover Snacks.image diagrams (see mermaid.lua)
      code = { border = "none" },
      pipe_table = { wrap = false, cell = "raw" },
      win_options = { concealcursor = { rendered = "nvc" } },
    },
  },
}
