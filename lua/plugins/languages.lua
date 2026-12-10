local tools = vim.fn.stdpath("data") .. "/pinned-tools"
local manifest = vim.fn.stdpath("config") .. "/tools/releases.json"
local pins = vim.json.decode(table.concat(vim.fn.readfile(manifest), "\n"))
local modules = tools .. "/node-lsp/node_modules"
local tsserver = (modules .. "/typescript/lib/tsserver.js"):gsub("/", "\\")
local node = tools .. "/" .. pins.node.directory .. "/node.exe"
local pwsh = tools .. "/" .. pins.pwsh.directory .. "/pwsh.exe"
local lua_ls = tools .. "/" .. pins.lua_ls.directory .. "/bin/lua-language-server.exe"
local pses = tools .. "/" .. pins.pses.directory
local log = vim.fn.stdpath("log")

local function quote_ps(value)
  return "'" .. value:gsub("'", "''") .. "'"
end

local pses_command = table.concat({
  "& " .. quote_ps(pses .. "/PowerShellEditorServices/Start-EditorServices.ps1"),
  "-BundledModulesPath " .. quote_ps(pses),
  "-LogPath " .. quote_ps(log .. "/powershell_es.log"),
  "-SessionDetailsPath " .. quote_ps(log .. "/powershell_es.session.json"),
  "-HostName Neovim -HostProfileId Neovim -HostVersion 1.0.0 -Stdio -LogLevel Warning",
}, " ")

return {
  {
    "LazyVim/LazyVim",
    opts = { news = { lazyvim = false } },
  },
  {
    "neovim/nvim-lspconfig",
    init = function()
      vim.api.nvim_create_autocmd("LspAttach", {
        group = vim.api.nvim_create_augroup("PinnedLspCompletion", { clear = true }),
        callback = function(event)
          local client = vim.lsp.get_client_by_id(event.data.client_id)
          if client and client:supports_method("textDocument/completion") then
            vim.lsp.completion.enable(true, client.id, event.buf, { autotrigger = true })
          end
        end,
      })
    end,
    opts = {
      servers = {
        lua_ls = { cmd = { lua_ls }, mason = false },
        powershell_es = {
          cmd = { pwsh, "-NoLogo", "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "RemoteSigned", "-Command", pses_command },
          mason = false,
        },
        ts_ls = {
          cmd = { node, modules .. "/typescript-language-server/lib/cli.mjs", "--stdio" },
          mason = false,
          init_options = {
            disableAutomaticTypingAcquisition = true,
            tsserver = { path = tsserver },
          },
        },
        yamlls = {
          cmd = { node, modules .. "/yaml-language-server/bin/yaml-language-server", "--stdio" },
          mason = false,
          settings = { yaml = { schemaStore = { enable = false }, validate = true } },
        },
      },
    },
  },
}
