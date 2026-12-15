# mock-lsp

A 40-line stdio language server whose only job is to write its own `/proc/self/cgroup` to a
file when it starts. Package it as a project plugin to see which cgroup puku-cli places a
language server in.

Layout expected by `puku-cli plugin`:

    <marketplace-dir>/.puku-plugin/marketplace.json     (marketplace.json here)
    <marketplace-dir>/plugins/mocklsp/mock_lsp.py
    <marketplace-dir>/plugins/mocklsp/.lsp.json         (lsp.json here, fix the absolute path)
    <marketplace-dir>/plugins/mocklsp/.puku-plugin/plugin.json

Then, inside a scratch project directory:

    puku-cli plugin marketplace add <marketplace-dir>/.puku-plugin/marketplace.json --scope project
    puku-cli plugin install mocklsp@qa-mock --scope project

and ask puku-cli to Read and Edit a `*.mock` file. The plugin manifest must be in
`.puku-plugin/` (a first attempt with `.plugin/` was rejected by `plugin validate`).
