// Package a release build with an explicit public file list. Run from repo root.
import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import { mkdirSync, readFileSync, readdirSync, writeFileSync } from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const source = 'build/beta-compiled';
const output = 'build/beta-web';
const label = 'Upcycle v0.1.0-beta.1';
const json = filename => JSON.parse(readFileSync(filename, 'utf8'));
const { hosting } = json('firebase.beta.json');
assert.equal(hosting.public, output);
assert.equal(hosting.site, 'upcycle-beta-1');
const packages = json('.dart_tool/package_config.json').packages;
const sdk = fileURLToPath(packages.find(p => p.name === 'flutter').rootUri);
const fonts = path.resolve(sdk, '../../bin/cache/artifacts/material_fonts');
const files = new Map();
const copy = name => files.set(name, readFileSync(path.join(source, name)));
const main = readFileSync(source + '/main.dart.js', 'utf8');
for (const marker of [label, 'upcycle.demo.projects.v1', 'Explore Demo']) {
  assert.ok(main.includes(marker), 'Missing beta build marker: ' + marker);
}
for (const marker of ['communityPublication', '/demo-upcycle/', 'publication_fixtures',
  'isolated-synthetic-accounts', '127.0.0.1', 'example.test', 'PRIVATE EXIF']) {
  assert.ok(!main.includes(marker), 'Unexpected development marker: ' + marker);
}
for (const name of [
  'main.dart.js', 'canvaskit/canvaskit.js', 'canvaskit/canvaskit.wasm',
  'assets/AssetManifest.bin.json', 'assets/NOTICES',
  'assets/assets/fonts/PlusJakartaSans.ttf', 'assets/assets/fonts/OFL.txt',
  'assets/fonts/MaterialIcons-Regular.otf', 'assets/packages/cupertino_icons/assets/CupertinoIcons.ttf',
  'assets/shaders/ink_sparkle.frag', 'assets/shaders/stretch_effect.frag',
  'assets/assets/images/onboarding/onboarding_1_discover_upcycling.png',
  'assets/assets/images/onboarding/onboarding_2_create_share.png',
  'assets/assets/images/onboarding/onboarding_3_track_progress.png',
]) copy(name);
for (const id of ['garden', 'tote', 'organiser']) {
  for (const slot of ['cover', 'result']) copy('assets/assets/images/demo/' + id + '-' + slot + '.jpg');
}

// Declaring Roboto avoids the engine's default remote Roboto request.
const manifest = json(source + '/assets/FontManifest.json');
const localFonts = [];
for (const [style, weight] of [['regular', 400], ['medium', 500], ['bold', 700]]) {
  const name = 'roboto-' + style + '.ttf';
  files.set('assets/fonts/' + name, readFileSync(path.join(fonts, name)));
  localFonts.push({ asset: 'fonts/' + name, weight });
}
manifest.push({ family: 'Roboto', fonts: localFonts });
files.set('assets/FontManifest.json', JSON.stringify(manifest));
files.set('assets/fonts/roboto_license.txt', readFileSync(path.join(fonts, 'roboto_license.txt')));
// Flutter 3.44's Noto Sans Symbols fallback, served at the engine's relative URL.
const symbols = 'notosanssymbols/v43/rP2up3q65FkAtHfwd-eIS2brbDN6gxP34F9jRRCe4W3gfQ8gb_VFRkzrbQ.woff2';
files.set('assets/fonts/' + symbols, readFileSync('tool/beta-fonts/NotoSansSymbols.woff2'));
files.set('assets/fonts/OFL.txt', readFileSync('tool/beta-fonts/OFL.txt'));

// Keep the development SDK loader in web/index.html out of Hosting. No service
// worker and no remote fallback downloads. Only the full CanvasKit variant ships.
let bootstrap = readFileSync(source + '/flutter_bootstrap.js', 'utf8');
assert.ok(bootstrap.includes('"useLocalCanvasKit":true'));
const loader = bootstrap.lastIndexOf('_flutter.loader.load(');
assert.ok(loader > 0);
bootstrap = bootstrap.slice(0, loader).replace(/\/\/# sourceMappingURL=.*$/gm, '');
files.set('flutter_bootstrap.js', bootstrap +
  "_flutter.loader.load({config:{canvasKitBaseUrl:'canvaskit/',canvasKitVariant:'full',fontFallbackBaseUrl:'assets/fonts/'}});\n");
files.set('favicon.png', readFileSync('tool/beta-icon.png'));
files.set('index.html', `<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <base href="/">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <meta name="theme-color" content="#245C43">
  <meta name="description" content="Explore illustrated upcycling tutorials and track your own projects in this browser. Free demonstration with no account or cloud sync.">
  <link rel="icon" type="image/png" href="/favicon.png">
  <link rel="apple-touch-icon" href="/favicon.png">
  <title>${label}</title>
</head>
<body style="background:#f7f7f0;color:#245c43">
  <noscript>Enable JavaScript to explore the Upcycle demo.</noscript>
  <script src="/flutter_bootstrap.js" async></script>
</body>
</html>
`);

mkdirSync(output, { recursive: true });
for (const entry of readdirSync(output, { recursive: true, withFileTypes: true })) {
  const name = path.relative(output, path.join(entry.parentPath, entry.name)).split(path.sep).join('/');
  assert.ok(entry.isDirectory() || (entry.isFile() && files.has(name)), 'Unexpected file: ' + name);
}
const inventory = {};
for (const [name, content] of files) {
  const bytes = Buffer.from(content);
  const data = bytes.toString('latin1');
  assert.ok(!/-----BEGIN [\w ]*PRIVATE KEY|AIza[\w-]{35}|[a-z]:[\\/]+Users[\\/]|\/Users\/|\/home\/[\w.-]+\/|firebase-adminsdk-|service_account\.json/i.test(data), 'Sensitive marker in ' + name);
  const destination = path.join(output, name);
  mkdirSync(path.dirname(destination), { recursive: true });
  writeFileSync(destination, bytes);
  inventory[name] = createHash('sha256').update(bytes).digest('hex');
}
writeFileSync('build/beta-checksums.json', JSON.stringify(inventory, null, 2));
console.log(files.size + ' allowlisted files. SHA-256 of main.dart.js: ' + inventory['main.dart.js']);
