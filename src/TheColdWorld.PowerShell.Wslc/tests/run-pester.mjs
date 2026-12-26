import { spawnSync } from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const testsDir = path.dirname(fileURLToPath(import.meta.url));

function findWindowsPwsh() {
  const usersRoot = '/mnt/c/Users';
  let users = [];
  try {
    users = fs.readdirSync(usersRoot).sort();
  } catch {
    users = [];
  }

  for (const user of users) {
    const appsRoot = path.join(usersRoot, user, 'AppData', 'Local', 'Microsoft', 'WindowsApps');
    let entries = [];
    try {
      entries = fs.readdirSync(appsRoot).filter((name) => name.startsWith('Microsoft.PowerShell_')).sort();
    } catch {
      continue;
    }

    for (const entry of entries) {
      const candidate = path.join(appsRoot, entry, 'pwsh.exe');
      if (fs.existsSync(candidate)) {
        return candidate;
      }
    }
  }

  const programFiles = '/mnt/c/Program Files/PowerShell/7/pwsh.exe';
  return fs.existsSync(programFiles) ? programFiles : null;
}

function resolvePwsh() {
  const configured = process.env.PWSH?.trim();
  if (configured) {
    return configured;
  }

  const probe = spawnSync('pwsh', ['-NoLogo', '-NoProfile', '-Command', '$PSVersionTable.PSVersion.Major'], {
    stdio: 'ignore',
  });
  if (!probe.error && probe.status === 0) {
    return 'pwsh';
  }

  if (process.platform === 'linux') {
    const discovered = findWindowsPwsh();
    if (discovered) {
      return discovered;
    }
  }

  return null;
}

function toWindowsPath(value) {
  const converted = spawnSync('wslpath', ['-w', value], { encoding: 'utf8' });
  return !converted.error && converted.status === 0 && converted.stdout.trim() ? converted.stdout.trim() : value;
}

const pwsh = resolvePwsh();
if (!pwsh) {
  console.error('PowerShell 7.5+ (pwsh) was not found.');
  console.error('Set PWSH to the pwsh executable, add pwsh to PATH, or run from WSL with a Windows PowerShell install under /mnt/c.');
  process.exit(1);
}

let runner = path.join(testsDir, 'Invoke-Tests.ps1');
if (process.platform === 'linux' && (pwsh.toLowerCase().endsWith('.exe') || pwsh.startsWith('/mnt/'))) {
  runner = toWindowsPath(runner);
}

const result = spawnSync(pwsh, ['-NoLogo', '-NoProfile', '-File', runner], { stdio: 'inherit' });
if (result.error) {
  console.error(`Failed to start PowerShell at '${pwsh}': ${result.error.message}`);
  console.error('Set PWSH to a valid PowerShell 7.5+ executable or add pwsh to PATH.');
  process.exit(1);
}

process.exit(result.status ?? 1);
