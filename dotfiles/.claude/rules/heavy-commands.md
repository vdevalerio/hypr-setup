# Heavy commands run with resource limits

When a Bash command may use a lot of CPU or RAM (dependency installs, builds, test suites, linters and
type checkers over a project, compilers, dev servers, video/audio processing, transcription, large data
jobs), put `capped -s` on its **first line**, then the command as usual:

    capped -s
    cd web && npm run build

- It moves that call's shell into a limited group (default 8 threads, 6 GB soft RAM ceiling, low CPU
  priority). Nothing is killed; `cd`, pipes and heredocs keep working. Each Bash call needs it again.
- Other sizes: `capped -c 4 -m 3G -s`. Ask for more only when the user wants speed over responsiveness.
- Not needed for light commands (git, ls, rg, reading files).
- It doesn't reach work done by a daemon (`docker build`, `docker compose`): containers have their own ceiling.
