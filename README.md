# LazyVim on Windows

This profile was tested with Neovim 0.12.7 x64 and LazyVim 16.0.2. It uses Snacks for file finding and the explorer, Tokyo Night for the theme, and Which Key for keybinding hints. Neovim provides LSP completion directly. Use Ctrl+X Ctrl+O in Insert mode to request completion and Space c f to format where the server supports it.

| Files | Support |
| --- | --- |
| PowerShell scripts, modules, and manifests | PowerShell Editor Services with a pinned PowerShell 7.6 LTS runtime |
| JavaScript, TypeScript, JSX, TSX | TypeScript Language Server with the pinned TypeScript SDK |
| Lua | Lua Language Server |
| YAML | YAML Language Server for diagnostics and formatting |
| INI, XML, JSON, TOML, and .env | Neovim filetype detection and syntax highlighting |

## Install or restore

With Neovim closed, back up the current profile and put these files in `%LOCALAPPDATA%\nvim`. For a fresh install, first install the [official Neovim 0.12.7 x64 release](https://github.com/neovim/neovim/releases/tag/v0.12.7). From the config directory, run the installer from PowerShell. It puts pinned dependencies under `%LOCALAPPDATA%\nvim-data` by default.

`powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\Install-Dependencies.ps1`

Startup loads the plugins listed in `plugin-pins.json` from a dedicated plugin directory. The profile disables automatic installs, update checks, project-local plugin specs, and Mason and Tree-sitter downloads. The YAML server uses local validation with the automatic SchemaStore catalog disabled.

## Update manually

1. Review the upstream changes for the dependency you want to update and close Neovim.
2. For a plugin, set the reviewed release tag and full commit in `plugin-pins.json` and record the same commit in `lazy-lock.json`. For a Windows runtime or server archive, update its URL, SHA-256, and versioned directory in `tools/releases.json`. For an npm server, pin the version in `tools/package.json` and review the regenerated `tools/package-lock.json`, including changed transitive packages. Generate that lock with `npm install --package-lock-only --ignore-scripts --no-audit` from `tools`.
3. Run `Install-Dependencies.ps1`. The installer verifies Git commits and archive hashes and installs npm packages from the lock using `npm ci --ignore-scripts`.
4. Start Neovim, open a sample file, and use `:checkhealth vim.lsp` to verify server attachment. Keep the previous pins and dependency backups until the update passes.
