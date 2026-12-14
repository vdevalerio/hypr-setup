-- Claude Code inside Neovim (LazyVim extra `ai.claudecode`, coder/claudecode.nvim).
-- The extra's "add file from the tree" key knows neo-tree/nvim-tree/oil only;
-- this setup's explorer is the Snacks picker.
return {
  "coder/claudecode.nvim",
  keys = {
    { "<leader>as", "<cmd>ClaudeCodeTreeAdd<cr>", desc = "Add file", ft = "snacks_picker_list" },
  },
}
