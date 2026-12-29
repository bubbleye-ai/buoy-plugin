// Secret finder for item text and reports: rules from gitleaks (src/secret-rules.js, generated) plus our own.
// Same steps as gitleaks: keyword pre-filter, regex, the secret's Shannon entropy, then allowlists and stopwords.
import { RULES, GLOBAL } from './secret-rules.mjs';

// Ours, for what gitleaks has no rule for. The secret is the first capture group, or the whole match without one.
const OWN = [
  // A Buoy key, alone, in a header, in /app#<key> or in an old list URL: the 32 characters after the list id are the secret; the id stays readable.
  { id: 'buoy-list-url', exact: true, re: /buoy_[A-Za-z0-9]{12}_([A-Za-z0-9]{32})/, keywords: ['buoy_'] },
  // scheme://user:password@host. Placeholders ($VAR, ${VAR}, <password>, ****, xxx) are left alone.
  { id: 'password-in-url', re: /\b[a-z][a-z0-9+.-]{1,20}:\/\/[^\s:/?#@]+:([^\s/?#@]+)@[^\s/?#@]/i, keywords: ['://'],
    allow: [{ target: 'secret', res: [/^(?:\$\{?\w+\}?|<[^>]*>|\*+|x+|\.\.\.|…)$/i] }] },
  // A PEM private key (gitleaks' private-key needs 64 characters of body). The secret is the whole block: from the header to the
  // matching END line, or to the end of the text when that line is missing.
  { id: 'pem-private-key', re: /-----BEGIN[ A-Z0-9_-]{0,100}PRIVATE KEY(?: BLOCK)?-----/, keywords: ['-----begin'],
    toEnd: /-----END[ A-Z0-9_-]{0,100}PRIVATE KEY(?: BLOCK)?-----/ },
];

// Rules whose secret has a fixed token shape: a todo that holds one is refused whole.
// Rewording cannot get past them. Every other rule (WARN) is saved with a warning and counted as a possible false alarm.
export const REFUSE = new Set([
  'buoy-list-url', 'pem-private-key',
  'private-key', 'aws-access-token', 'gcp-api-key', 'azure-ad-client-secret',
  'github-pat', 'github-oauth', 'github-app-token', 'github-refresh-token', 'github-fine-grained-pat', 'gitlab-pat', 'gitlab-pat-routable',
  'openai-api-key', 'anthropic-api-key', 'anthropic-admin-api-key', 'huggingface-access-token',
  'slack-bot-token', 'slack-user-token', 'slack-app-token', 'slack-webhook-url',
  'stripe-access-token', 'twilio-api-key', 'sendgrid-api-token', 'npm-access-token', 'pypi-upload-token', 'digitalocean-pat',
  'digitalocean-access-token', 'heroku-api-key-v2', 'shopify-access-token', 'shopify-shared-secret',
]);
export const WARN = new Set(['discord-api-token', 'telegram-bot-api-token', 'cloudflare-api-key', 'cloudflare-global-api-key', 'jwt', 'generic-api-key', 'password-in-url']);

// Our additions to gitleaks' allowlists, for text people write in todos.
const EXTRA_ALLOW = {
  // A UUID after "key:" is nearly always an id (idempotency key, order id), not a credential.
  'generic-api-key': [{ target: 'secret', res: [/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i] }],
};

// What may stand directly after a token. gitleaks reads code, so most of its rules want a space, a quote, ; or the end (END). A todo is a sentence: "npm_...: rotate it",
// "npm_...，請換掉". A token of a known shape ends where a character comes that it cannot hold. The generic rule takes nearly any word after "key:", so it gets only
// punctuation and what is not ASCII: with / as well, each path after such a word would be a secret. The Azure rule has its own sides.
const END = String.raw`(?:[\x60'"\s;]|\\[nr]|$)`, AZURE = [String.raw`(?:^|[\\'"\x60\s>=:(,)])`, String.raw`(?:$|[\\'"\x60\s<),])`];
const endsInText = r => r.re.source.replace(END, r.id === 'generic-api-key' ? String.raw`(?:[\x60'"\s;:,)\]}!?]|[^\x00-\x7F]|\\[nr]|$)` : String.raw`(?![\w-])`)
  .replace(AZURE[0], String.raw`(?:^|[\\'"\x60\s>=:(,)]|[^\x00-\x7F])`).replace(AZURE[1], String.raw`(?![\w~-])`);
const ALL = [...RULES, ...OWN].map(r => ({
  entropy: 0, group: 0, ...r, allow: [...(r.allow ?? []), ...(EXTRA_ALLOW[r.id] ?? [])],
  re: new RegExp(endsInText(r), r.re.flags + 'gd'),
  digit: r.id.startsWith('generic'),  // gitleaks: a generic secret must contain a digit
}));

// Every rule, compiled (tests build worst-case input from the keywords and compare matches()).
export const COMPILED = ALL;

export function entropy(s) {
  const n = new Map();
  for (const c of s) n.set(c, (n.get(c) ?? 0) + 1);
  let h = 0;
  for (const k of n.values()) { const p = k / s.length; h -= p * Math.log2(p); }
  return h;
}

const lineOf = (t, a, b) => t.slice(t.lastIndexOf('\n', a - 1) + 1, (i => i < 0 ? t.length : i)(t.indexOf('\n', b)));
const hit = (list, s, low) => (list.res ?? []).some(re => re.test(s)) || (list.stopwords ?? []).some(w => low.includes(w));

function allowed(r, secret, match, line) {
  const low = secret.toLowerCase();
  // Not for a rule with an exact form: "false" inside a Buoy key is chance, not a placeholder.
  if (!r.exact && hit(GLOBAL, secret, low)) return true;
  // Regexes test the allowlist's target; stopwords always test the secret.
  return r.allow.some(a => hit(a, a.target === 'match' ? match : a.target === 'line' ? line : secret, low));
}

// Each regex match of rule r in text, with the match's bounds. prefix: widen the match left over [\w.-] characters,
// as gitleaks' leading [\w.-]{0,50}? would, but not into the previous match.
export function* matches(r, text) {
  let last = 0;
  for (const m of text.matchAll(r.re)) {
    let start = m.index;
    const end = m.index + m[0].length, from = Math.max(last, start - (r.prefix ?? 0));
    while (start > from && /[\w.-]/.test(text[start - 1])) start--;
    last = end;
    yield { m, start, end };
  }
}

// Every secret in text: [{ id, start, end }] with the secret at text.slice(start, end).
export function find(text) {
  const low = text.toLowerCase(), out = [];
  for (const r of ALL) {
    if (r.keywords.length && !r.keywords.some(k => low.includes(k))) continue;
    for (const { m, start, end } of matches(r, text)) {
      const g = r.group || Math.max(0, m.findIndex((x, i) => i > 0 && x));
      const secret = m[g];
      if (!secret) continue;
      if (r.entropy && (entropy(secret) <= r.entropy || (r.digit && !/\d/.test(secret)))) continue;
      if (allowed(r, secret, text.slice(start, end), lineOf(text, start, end))) continue;
      if (r.toEnd) { const e = r.toEnd.exec(text.slice(end)); out.push({ id: r.id, start, end: e ? end + e.index + e[0].length : text.length }); continue; }
      out.push({ id: r.id, start: m.indices[g][0], end: m.indices[g][1] });
    }
  }
  return out;
}

// text with every secret replaced by '…'.
export function redact(text) {
  const spans = find(text).sort((a, b) => a.start - b.start), parts = [];
  let at = 0;
  for (const s of spans) {
    if (s.end <= at) continue;
    parts.push(text.slice(at, Math.max(at, s.start)), '…');
    at = s.end;
  }
  return parts.join('') + text.slice(at);
}
