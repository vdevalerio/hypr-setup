#!/usr/bin/env node
// PreToolUse(Bash): refuses a heavy command that doesn't use `capped`, so it is sent again with
// `capped -s` (see ~/.claude/rules/heavy-commands.md). It never rewrites or approves anything:
// the permission flow stays as it is. Any error lets the command through.
import { accessSync, constants, readFileSync } from 'node:fs';

const PM = '(?:npm|pnpm|yarn|bun)(?:\\s+(?:-[-\\w]+(?:=\\S+)?|(?:-C|--dir|--prefix|--filter)\\s+\\S+))*';
const TOOLS = '(?:tsc|jest|vitest|eslint|webpack|turbo|nx|next\\s+(?:build|dev)|vite(?:\\s+build)?|ng\\s+(?:build|test|serve)|playwright\\s+test)';
const HEAVY = [
  `${PM}\\s+(?:install|i|ci|add|update|rebuild)`,
  `${PM}\\s+(?:(?:run|run-script)\\s+)?(?:build|test|t|lint|typecheck|type-check|e2e|coverage|compile|dev|start)(?::[\\w:-]+)?`,
  `(?:(?:npx|bunx|pnpm\\s+exec|pnpm\\s+dlx|yarn\\s+dlx)\\s+)?${TOOLS}`,
  '(?:(?:uv|poetry)\\s+run\\s+)?(?:(?:python3?\\s+-m\\s+)?(?:pytest|mypy)|pyright)',
  '(?:(?:python3?\\s+-m\\s+|uv\\s+)?pip3?\\s+install|uv\\s+sync|poetry\\s+install)',
  'cargo\\s+(?:build|b|test|t|clippy|check|run|r|install|bench|doc)',
  'go\\s+(?:build|test|run|vet|install)',
  '(?:golangci-lint|make|ninja|makepkg|ffmpeg|transcribe|phpunit)',
  'cmake\\s+--build',
  '(?:\\./)?(?:mvnw?|gradlew?)',
  'composer\\s+(?:install|update)',
];
// only at a command position, optionally after VAR=value, time, nice or timeout
const AT_COMMAND = '(?:^|[;&|(\\n])\\s*(?:(?:\\w+=\\S*|time|nice(?:\\s+-n\\s+\\d+)?|timeout\\s+\\S+|env)\\s+)*';
const heavy = new RegExp(`${AT_COMMAND}(?:${HEAVY.join('|')})(?=$|[\\s;&|)<>])`);
const capped = new RegExp(`${AT_COMMAND}(?:\\S*/)?capped(?=\\s)`);
const asksOnlyForInfo = /\s(?:--version|--help)(?=$|[\s;&|)])/;

// heredoc bodies and quoted text are data (commit messages, search patterns), not commands
const code = (cmd) => cmd
  .replace(/<<-?\s*(["']?)(\w+)\1([^\n]*)\n[\s\S]*?\n\s*\2(?=\n|$)/g, '$3')
  .replace(/'[^']*'|"(?:\\.|[^"\\])*"/g, 'Q')
  .replace(/(^|\s)#[^\n]*/g, '$1');

try {
  const command = code(JSON.parse(readFileSync(0, 'utf8')).tool_input?.command ?? '');
  if (capped.test(command) || asksOnlyForInfo.test(command) || !heavy.test(command)) process.exit(0);
  accessSync(`${process.env.HOME}/.local/bin/capped`, constants.X_OK);
  process.stdout.write(JSON.stringify({
    hookSpecificOutput: {
      hookEventName: 'PreToolUse',
      permissionDecision: 'deny',
      permissionDecisionReason: 'This command can be heavy on CPU/RAM. Send it again with `capped -s` on its own first line (other sizes: `capped -c 4 -m 3G -s`).',
    },
  }));
} catch {
  process.exit(0);
}
