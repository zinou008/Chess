const http = require('http'), os = require('os'), crypto = require('crypto');
const { spawn } = require('child_process');
const { SUPABASE_URL, SUPABASE_KEY, STOCKFISH = 'stockfish', PORT = 8080 } = process.env;
const DEPTH = +process.env.DEPTH || 26;
const FEN = /^[pnbrqkPNBRQK1-8/]+ [wb] [KQkqA-Ha-h-]+ (-|[a-h][36]) \d+ \d+$/;
const jobs = new Map(), queue = [];
let current = null, onLine = () => {};

const engine = spawn(STOCKFISH);
engine.on('exit', () => process.exit(1)); // the host restarts us
require('readline').createInterface({ input: engine.stdout }).on('line', (l) => onLine(l));
const say = (c) => engine.stdin.write(c + '\n');
say('uci');
say(`setoption name Threads value ${+process.env.THREADS || os.availableParallelism()}`);
say(`setoption name Hash value ${+process.env.HASH || 512}`);
say('setoption name MultiPV value 3');

const search = (fen) => new Promise((resolve) => {
  const found = {};
  onLine = (l) => {
    if (l.startsWith('bestmove')) {
      return resolve({ best: l.split(' ')[1], lines: Object.keys(found).sort().map((k) => found[k]) });
    }
    const m = l.match(/ multipv (\d+) .*?score (cp|mate) (-?\d+).*? pv (.+)/);
    if (m && !l.includes('bound')) found[m[1]] = { [m[2]]: +m[3], pv: m[4].split(' ') };
  };
  say('position fen ' + fen);
  say('go depth ' + DEPTH);
});

async function pump() {
  if (current) return;
  while ((current = queue.shift())) {
    for (const fen of current.fens) {
      if (current.cancelled) break;
      current.results.push(await search(fen));
    }
  }
}

function cancel(job) {
  job.cancelled = true;
  if (job === current) say('stop');
  jobs.delete(job.id);
}
// Drop jobs nobody has asked about for 15 minutes.
setInterval(() => jobs.forEach((j) => Date.now() - j.seen > 9e5 && cancel(j)), 60000);

const supabase = (path, token, body) => fetch(SUPABASE_URL + path, {
  method: body ? 'POST' : 'GET',
  headers: { apikey: SUPABASE_KEY, authorization: token, 'content-type': 'application/json' },
  body: body && JSON.stringify(body),
});
const NO_CREDITS = 'Not enough credits today. They reset tomorrow.';

async function handle(req) {
  const token = req.headers.authorization || '';
  const auth = await supabase('/auth/v1/user', token);
  if (!auth.ok) return [401, { error: 'Please sign in again.' }];
  const user = (await auth.json()).id;

  if (req.method === 'POST' && req.url === '/jobs') {
    let body = '';
    for await (const chunk of req) if ((body += chunk).length > 1e5) return [413, { error: 'Game too long.' }];
    const { fens } = JSON.parse(body);
    if (!Array.isArray(fens) || !fens.length || fens.length > 400 || !fens.every((f) => FEN.test(f))) {
      return [400, { error: 'Invalid game.' }];
    }
    const wallet = await (await supabase('/rest/v1/rpc/get_wallet', token, {})).json();
    if (!(wallet.daily_credits + wallet.paid_credits >= 50)) return [402, { error: NO_CREDITS }];
    if ([...jobs.values()].some((j) => j.user === user && j.results.length < j.fens.length)) {
      return [409, { error: 'You already have a review running.' }];
    }
    const job = { id: crypto.randomUUID(), user, fens, results: [], seen: Date.now() };
    jobs.set(job.id, job);
    queue.push(job);
    pump();
    return [200, { id: job.id }];
  }

  const job = jobs.get(req.url.split('/')[2]);
  if (!job || job.user !== user) return [404, { error: 'Review not found. Start it again.' }];
  if (req.method === 'DELETE') {
    cancel(job);
    return [200, {}];
  }
  job.seen = Date.now();
  const done = job.results.length;
  if (done < job.fens.length) return [200, { done }];
  // Charged on delivery; the job id makes a repeat request free.
  const paid = await supabase('/rest/v1/rpc/spend_credits', token, { p_kind: 'pro', p_request_id: job.id });
  if (!paid.ok) return [402, { error: NO_CREDITS }];
  return [200, { done, results: job.results }];
}

http.createServer(async (req, res) => {
  const [status, data] = await handle(req).catch((e) => (console.error(e), [500, { error: 'Server error.' }]));
  res.writeHead(status, { 'content-type': 'application/json' }).end(JSON.stringify(data));
}).listen(PORT);
