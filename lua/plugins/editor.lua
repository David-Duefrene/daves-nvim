return {
  { "lewis6991/gitsigns.nvim" },
  { "nvim-lualine/lualine.nvim" },
  { "nvim-mini/mini.pairs" },
  {
    "folke/persistence.nvim",
    init = function()
      vim.api.nvim_create_autocmd("VimEnter", {
        group = vim.api.nvim_create_augroup("LazyVimRestoreSession", { clear = true }),
        once = true,
        callback = function()
          if vim.fn.argc(-1) == 0 and vim.v.this_session == "" and vim.api.nvim_buf_get_name(0) == ""
            and vim.bo.buftype == "" and not vim.bo.modified and not vim.tbl_contains(vim.v.argv, "-")
          then
            require("persistence").load()
          end
        end,
      })
    end,
  },
}
