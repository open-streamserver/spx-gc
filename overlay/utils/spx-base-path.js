/* ---------------------------------------------------------------------------
   spx-gc: operating SPX below a subpath (SPX_BASE_PATH, e.g. /spx)

   SPX uses absolute paths everywhere (/css/..., /renderer, /socket.io/ ...).
   This module makes SPX reachable below <SPX_BASE_PATH>/... as well, without
   rewriting the original code:

   1. attachToServer(): removes the prefix from every incoming request before
      Express or socket.io see it (WebSocket upgrades included). Requests
      without the prefix keep working, e.g. for internal access without a
      reverse proxy.
   2. middleware(): only for requests that came with the prefix:
        - HTML, CSS and JavaScript: absolute paths to SPX folders and routes
          get the prefix ("/css/x.css" -> "/spx/css/x.css").
        - socket.io clients connect through <prefix>/socket.io.
        - Redirects (Location) and cookie paths get the prefix.

   Limits: paths that are only put together in the browser from data (e.g. an
   absolute image path stored in a rundown) reach the server without the
   prefix. A reverse proxy can recognize such requests by the Referer header.
--------------------------------------------------------------------------- */

const fs = require('fs');
const path = require('path');

function normalizeBasePath(value) {
  let p = String(value || '').trim();
  if (p === '' || p === '/') {
    return '';
  }
  if (!p.startsWith('/')) {
    p = '/' + p;
  }
  p = p.replace(/\/+$/, '');
  if (!/^(\/[A-Za-z0-9._~-]+)+$/.test(p)) {
    throw new Error('SPX_BASE_PATH "' + value + '" is invalid (examples: /spx or /graphics/spx).');
  }
  return p;
}

const BASE = normalizeBasePath(process.env.SPX_BASE_PATH);

// Routes of the SPX server whose paths appear in pages and scripts.
const ROUTE_SEGMENTS = [
  'admin', 'api', 'CCG', 'config', 'control', 'controljson', 'fileBrowser', 'files', 'gc',
  'logger', 'login', 'logout', 'register', 'renderer', 'renderwindow', 'saveauthpolicy',
  'show', 'shows', 'socket.io', 'system', 'templates',
];

// Plus every entry of the static folders (static/ and ASSETS/), because Express
// serves them directly below /. ASSETS can change at runtime -> cache briefly.
const STATIC_DIRS = [
  path.join(__dirname, '..', 'static'),
  path.join(process.cwd(), 'static'),
  path.join(process.cwd(), 'ASSETS'),
];
let segmentCache = { time: 0, regex: null };

function escapeRegex(s) {
  return s.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
}

function segmentRegex() {
  const now = Date.now();
  if (segmentCache.regex && now - segmentCache.time < 30000) {
    return segmentCache.regex;
  }
  const segments = new Set(ROUTE_SEGMENTS);
  for (const dir of STATIC_DIRS) {
    try {
      for (const entry of fs.readdirSync(dir)) {
        if (/^[A-Za-z0-9._~-]+$/.test(entry)) {
          segments.add(entry);
        }
      }
    } catch (e) {
      // folder missing -> ignore
    }
  }
  const alternatives = [...segments].sort((a, b) => b.length - a.length).map(escapeRegex).join('|');
  // Quote or "(" (CSS url(...)), then /<segment>, then end of path or a separator.
  const regex = new RegExp('(["\'`(])/(' + alternatives + ')(?=[/?#"\'`)\\s]|$)', 'g');
  segmentCache = { time: now, regex: regex };
  return regex;
}

function socketShim() {
  const socketPath = JSON.stringify(BASE + '/socket.io');
  return (
    '<script>window.SPX_BASE_PATH=' + JSON.stringify(BASE) + ';' +
    '(function(){var o=window.io;if(typeof o!=="function"||o.__spxBasePath)return;' +
    'var w=function(u,opts){if(u&&typeof u==="object"){opts=u;u=undefined;}' +
    'opts=Object.assign({path:' + socketPath + '},opts||{});' +
    'return u===undefined?o(opts):o(u,opts);};' +
    'for(var k in o){try{w[k]=o[k];}catch(e){}}w.__spxBasePath=true;window.io=w;})();</script>'
  );
}

function rewriteBody(body, contentType) {
  let out = body.replace(segmentRegex(), (match, quote, segment) => quote + BASE + '/' + segment);
  // Links to the home page "/" (only unambiguous cases, not every '/' in the code)
  out = out.replace(/\b(href|action)=(["'])\/\2/g, '$1=$2' + BASE + '/$2');
  out = out.replace(/(\blocation(?:\.href)?\s*=\s*)(["'])\/\2/g, '$1$2' + BASE + '/$2');
  if (/text\/html/i.test(contentType)) {
    // Switch the socket.io client to the path with prefix, right after the library is loaded
    out = out.replace(
      /(<script[^>]*\bsrc=["'][^"']*socket\.io(?:\.min)?\.js["'][^>]*>\s*<\/script>)/gi,
      (m) => m + socketShim()
    );
  }
  return out;
}

function prefixLocation(value) {
  if (typeof value === 'string' && value.startsWith('/') && !value.startsWith('//') && !value.startsWith(BASE + '/')) {
    return BASE + value;
  }
  return value;
}

function prefixCookiePath(value) {
  const fix = (cookie) => String(cookie).replace(/;\s*Path=\/(?=;|$)/i, '; Path=' + BASE);
  return Array.isArray(value) ? value.map(fix) : fix(value);
}

function stripBasePath(req) {
  req.spxBasePath = '';
  if (!BASE || typeof req.url !== 'string') {
    return;
  }
  const url = req.url;
  if (url === BASE || url.startsWith(BASE + '/') || url.startsWith(BASE + '?')) {
    let rest = url.slice(BASE.length);
    if (rest === '' || rest.startsWith('?')) {
      rest = '/' + rest;
    }
    req.url = rest;
    req.spxBasePath = BASE;
  }
}

// Call on the HTTP server before socket.io is attached.
function attachToServer(server) {
  if (!BASE) {
    return;
  }
  const originalEmit = server.emit;
  server.emit = function (event, req, ...rest) {
    if ((event === 'request' || event === 'upgrade') && req) {
      stripBasePath(req);
    }
    return originalEmit.call(this, event, req, ...rest);
  };
}

const REWRITE_TYPES = /text\/html|javascript|text\/css/i;
const SKIP_FILES = /(\.min\.js|socket\.io\.js|\.map)$/i;

// Express middleware, include it before all others.
function middleware(req, res, next) {
  if (!BASE || !req.spxBasePath) {
    return next();
  }

  const originalSetHeader = res.setHeader;
  res.setHeader = function (name, value) {
    const lower = String(name).toLowerCase();
    if (lower === 'location') {
      value = prefixLocation(value);
    } else if (lower === 'set-cookie') {
      value = prefixCookiePath(value);
    }
    return originalSetHeader.call(this, name, value);
  };

  if (req.method === 'HEAD' || SKIP_FILES.test(req.path || '')) {
    return next();
  }

  const originalWriteHead = res.writeHead;
  const originalWrite = res.write;
  const originalEnd = res.end;
  let decided = false;
  let rewriting = false;
  let contentType = '';
  let chunks = [];
  let headArgs = null;

  function headerFromArgs(args, name) {
    const headers = args.find((a) => a && typeof a === 'object' && !Array.isArray(a));
    if (!headers) {
      return undefined;
    }
    const key = Object.keys(headers).find((k) => k.toLowerCase() === name);
    return key ? headers[key] : undefined;
  }

  function decide(args) {
    if (decided) {
      return;
    }
    decided = true;
    contentType = String((args && headerFromArgs(args, 'content-type')) || res.getHeader('content-type') || '');
    const status = (args && typeof args[0] === 'number') ? args[0] : res.statusCode;
    rewriting = REWRITE_TYPES.test(contentType) && status !== 204 && status !== 304;
  }

  res.writeHead = function (...args) {
    decide(args);
    if (rewriting) {
      headArgs = args;
      return res;
    }
    return originalWriteHead.apply(res, args);
  };

  res.write = function (chunk, encoding, callback) {
    decide();
    if (!rewriting) {
      return originalWrite.call(res, chunk, encoding, callback);
    }
    if (typeof encoding === 'function') {
      callback = encoding;
      encoding = undefined;
    }
    if (chunk) {
      chunks.push(Buffer.isBuffer(chunk) ? chunk : Buffer.from(chunk, encoding || 'utf8'));
    }
    if (callback) {
      process.nextTick(callback);
    }
    return true;
  };

  res.end = function (chunk, encoding, callback) {
    decide();
    if (!rewriting) {
      return originalEnd.call(res, chunk, encoding, callback);
    }
    if (typeof chunk === 'function') {
      callback = chunk;
      chunk = undefined;
    } else if (typeof encoding === 'function') {
      callback = encoding;
      encoding = undefined;
    }
    if (chunk) {
      chunks.push(Buffer.isBuffer(chunk) ? chunk : Buffer.from(chunk, encoding || 'utf8'));
    }
    let body = Buffer.concat(chunks).toString('utf8');
    chunks = [];
    try {
      body = rewriteBody(body, contentType);
    } catch (e) {
      // when in doubt, deliver unchanged
    }
    const length = Buffer.byteLength(body, 'utf8');
    if (headArgs) {
      for (const a of headArgs) {
        if (a && typeof a === 'object' && !Array.isArray(a)) {
          for (const k of Object.keys(a)) {
            if (k.toLowerCase() === 'content-length') {
              delete a[k];
            }
          }
        }
      }
    }
    res.removeHeader('Content-Length');
    res.setHeader('Content-Length', length);
    // Restore the originals: end() calls writeHead() internally to send the headers.
    res.writeHead = originalWriteHead;
    res.write = originalWrite;
    res.end = originalEnd;
    if (headArgs) {
      originalWriteHead.apply(res, headArgs);
    }
    return originalEnd.call(res, body, 'utf8', callback);
  };

  next();
}

module.exports = { BASE, attachToServer, middleware, rewriteBody, normalizeBasePath };
