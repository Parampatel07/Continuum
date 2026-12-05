# FAQ

**Does my chat history sync?** No. Only files sync. Anything said in chat that matters must end up in a file;
the `/handoff` step does that.

**Why does the cloud session work on a `claude/...` branch?** Cloud sessions often create their own branch.
Continuum pushes it and reminds Claude to note it in `PROGRESS.md`. Merge it on the laptop
(`git fetch && git merge origin/claude/...`) or through a pull request.

**Will it push to `main` by itself?** No. The auto-save never pushes to `main`/`master` unless you change
`protectedBranches`. Claude may push during `/handoff` because the instructions ask it to; that is a normal,
visible step you can see in the chat.

**Can it lose my work?** It never force-pushes, resets, or merges diverged branches, and it skips the pull
when you have uncommitted changes. The worst case is a commit that is not pushed yet; the message says so.

**Does it need `jq`, Node or Python?** The hooks need only `git` and `bash` (or PowerShell). The bash installer
uses `python3` (or `perl`) to edit `settings.json`; the PowerShell installer needs nothing extra.

**What about secrets?** Common secret file names are never auto-committed or auto-pushed. See
[configuration.md](configuration.md#secret-files). Keep secrets in gitignored files.

**Can I turn it off for a moment?** `CONTINUUM_DISABLE=1`.

**Can I use another docs folder?** Yes: `--docs-dir notes` when installing.
