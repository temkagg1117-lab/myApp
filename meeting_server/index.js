// Backwards-compatible npm start launcher. All transcription is performed
// locally by Python faster-whisper; there are no paid API calls.
import {spawn} from 'node:child_process';
import {existsSync} from 'node:fs';
import {dirname, join} from 'node:path';
import {fileURLToPath} from 'node:url';
const root = dirname(fileURLToPath(import.meta.url));
const python = join(root, '.venv', 'Scripts', 'python.exe');
if (!existsSync(python)) {
  process.stderr.write('Python venv missing. Run: powershell -ExecutionPolicy Bypass -File .\\tool\\setup_local_whisper.ps1\n');
  process.exit(1);
}
const child = spawn(python, ['local_server.py'], {cwd: root, stdio: 'inherit'});
child.on('error', e => {process.stderr.write(e.message + '\n'); process.exitCode = 1;});
child.on('exit', code => {process.exitCode = code || 0;});
process.on('SIGINT', () => child.kill('SIGINT'));
process.on('SIGTERM', () => child.kill('SIGTERM'));
