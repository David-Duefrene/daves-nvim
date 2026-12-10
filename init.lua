if vim.fn.has("nvim-0.12") == 0 then
  error("This profile requires Neovim 0.12 or newer. Install the pinned release first.")
end

local config = vim.fn.stdpath("config")
local root = vim.fn.stdpath("data") .. "/lazy-pinned"
local pins = vim.json.decode(table.concat(vim.fn.readfile(config .. "/plugin-pins.json"), "\n"))
local manager = root .. "/lazy.nvim"
if not vim.uv.fs_stat(manager .. "/lua/lazy/init.lua") then
  error("Pinned plugins are missing. Run Install-Dependencies.ps1 from the config directory.")
end

vim.opt.rtp:prepend(manager)
local specs = {
  { "LazyVim/LazyVim", import = "lazyvim.plugins" },
  { import = "plugins" },
}
for _, pin in pairs(pins) do
  specs[#specs + 1] = { pin.repo, commit = pin.commit, pin = true, build = false }
end

require("lazy").setup({
  root = root,
  spec = specs,
  defaults = {
    cond = function(plugin)
      local pin = pins[plugin.name]
      return pin ~= nil and plugin.url == "https://github.com/" .. pin.repo .. ".git"
    end,
  },
  install = { missing = false, colorscheme = { "tokyonight", "habamax" } },
  checker = { enabled = false },
  change_detection = { enabled = false },
  local_spec = false,
  pkg = { enabled = false },
  rocks = { enabled = false },
})
