import { execFileSync } from 'node:child_process';
import { copyFileSync, cpSync, mkdirSync, readFileSync, readdirSync, writeFileSync } from 'node:fs';
import { join, resolve } from 'node:path';

const [upstream, output] = process.argv.slice(2);
const ui = resolve(upstream, 'ui');
const build = join(ui, 'dist-pages');
const read = path => readFileSync(path, 'utf8');
const data = join(build, 'demo-data');
const index = JSON.parse(read(join(data, 'w/self/index.json')));
for (const file of Object.keys(index.files)) {
  execFileSync('git', ['ls-files', '--error-unmatch', '--', file]);
}
for (const file of readdirSync(data, {recursive: true})) {
  if (!file.endsWith('.json')) continue;
  const json = read(join(data, file));
  if (/\/(?:home|Users|tmp|mnt|private|workspace)\/|[A-Z]:\\\\Users\\\\|@gmail\.com|gh[pousr]_|github_pat_|-----BEGIN [A-Z ]*PRIVATE KEY-----/i.test(json)) {
    throw Error('公開対象を確認してください ' + file);
  }
}

const packages = JSON.parse(execFileSync('pnpm', ['licenses', 'list', '--prod', '--json'], {cwd: ui, encoding: 'utf8'}));
const notices = [
  'Task Calendar 設計資料 — AEL Workbench 0.2.0',
  'https://github.com/0xff-ai/ael/tree/v0.2.0',
  'Task Calendar 用にページのタイトルとライセンス表示を変更しました。',
  read(join(upstream, 'LICENSE')),
  'Geist Sans / Mono / Serif', read('third-party/Geist-OFL.txt'),
  'elkjs 0.12.2 は EPL-2.0 で配布します。ソースコードは以下から取得できます。',
  'https://github.com/kieler/elkjs/archive/4ef2a1def157aab8a5ba6ae0807f888c982f8f7d.zip',
];
for (const pkg of Object.values(packages).flat()) {
  for (const dir of pkg.paths) {
    const {name, version} = JSON.parse(read(join(dir, 'package.json')));
    const files = readdirSync(dir).filter(file => /^(licen[cs]e|notice|copying|ofl)([._-]|$)/i.test(file));
    if (!files.length) throw Error('ライセンスファイルがありません ' + name);
    notices.push(name + ' ' + version, ...files.map(file => read(join(dir, file))));
  }
}

mkdirSync(output, {recursive: true});
copyFileSync('index.html', join(output, 'index.html'));
copyFileSync(join(build, '404.html'), join(output, '404.html'));
const target = join(output, 'ael');
cpSync(build, target, {recursive: true});
writeFileSync(join(target, 'licenses.txt'), notices.join('\n\n'));
const html = read(join(build, 'index.html'))
  .replace(/<title>.*?<\/title>/, '<title>Task Calendar | AEL Workbench</title>')
  .replace('<body>', `<body>
    <!-- Modified for Task Calendar: page title and license link. -->
    <style>#root{height:calc(100dvh - 22px)!important}footer#credits{position:fixed;inset:auto 0 0;background:#f4f6f9;text-align:right;font:12px/22px sans-serif;padding:0 12px}#credits a{color:#38516d}</style>
    <footer id="credits"><a href="/calendar202611/ael/licenses.txt">AEL Workbench · ライセンス</a></footer>`);
writeFileSync(join(target, 'index.html'), html);
