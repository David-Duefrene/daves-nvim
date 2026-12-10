vim.g.lazyvim_picker = "snacks"
vim.g.lazyvim_explorer = "snacks"
vim.g.autoformat = false
vim.opt.exrc = false
vim.opt.completeopt = { "menu", "menuone", "noselect", "popup" }

vim.filetype.add({
  extension = {
    ps1xml = "xml",
    csproj = "xml",
    fsproj = "xml",
    vbproj = "xml",
    xaml = "xml",
  },
  filename = {
    [".env"] = "sh",
  },
})
