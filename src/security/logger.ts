type Level = 'debug' | 'info' | 'warn' | 'error';

const REDACTED = '[redacted]';

export function sanitizeLogArg(arg: unknown): string | number | boolean | null {
  if (arg === null || arg === undefined) return null;
  if (typeof arg === 'number' || typeof arg === 'boolean') return arg;
  if (arg instanceof Error) return sanitizeLogArg(`${arg.name}: ${arg.message}`);
  if (typeof arg === 'bigint') return arg.toString();
  if (typeof arg !== 'string') return '[object]';
  const words = arg.trim().split(/\s+/);
  if (arg.length > 40 && words.length >= 12) return REDACTED;
  if (/\b[0-9a-fA-F]{64}\b/.test(arg)) return REDACTED;
  return arg;
}

function write(level: Level, args: unknown[]) {
  if (!__DEV__) return;
  const safe = args.map(sanitizeLogArg);
  const sink = globalThis.console?.[level];
  if (typeof sink === 'function') sink.call(globalThis.console, '[app]', ...safe);
}

export const logger = {
  debug: (...args: unknown[]) => write('debug', args),
  info: (...args: unknown[]) => write('info', args),
  warn: (...args: unknown[]) => write('warn', args),
  error: (...args: unknown[]) => write('error', args),
};
