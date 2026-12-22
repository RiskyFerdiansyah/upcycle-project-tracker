// Independent server process and Admin connection. No service key or in-memory result.
import { close } from './publication_fixtures.mjs';
import { history } from '../functions/engagement.js';

try {
  let input = '';
  for await (const chunk of process.stdin) input += chunk;
  const { token, request } = JSON.parse(input);
  process.stdout.write(JSON.stringify(await history(token, request)));
} catch {
  process.exitCode = 1;
} finally {
  await close();
}
