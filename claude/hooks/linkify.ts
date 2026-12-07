// Turns issue references (ENG-123) in markdown into links, leaving code,
// links and URLs as they are.

export type Refs = {
  /** Matches every reference, each as a whole word, for the configured keys. */
  pattern: RegExp
  /** Matches a string that is one reference and nothing else. */
  whole: RegExp
  /** The issue's URL for a reference. */
  url: (id: string) => string
}

/**
 * The refs the options describe, or undefined when they describe none: no
 * keys, or a URL that is not http(s) or has no %s.
 */
export function parseRefs(keys: string, url: string): Refs | undefined {
  const list = keys.split(/[\s,]+/).filter(k => /^[A-Za-z][A-Za-z0-9]*$/.test(k))
  if (list.length === 0 || !/^https?:\/\//.test(url) || !url.includes('%s')) {
    return undefined
  }
  const ref = `(?:${list.join('|')})-\\d+`
  return {
    pattern: new RegExp(`(?<![\\w-])${ref}(?!\\w)`, 'g'),
    whole: new RegExp(`^${ref}$`),
    url: id => url.split('%s').join(id),
  }
}

// What a line's prose must not be linked inside: code spans, markdown links
// and images (inline or by reference), autolinks, bare URLs.
const SKIP =
  /(`+)(.+?)\1(?!`)|!?\[[^\]\n]*\]\([^)\n]*\)|!?\[[^\]\n]*\]\[[^\]\n]*\]|<[a-z][a-z0-9+.-]*:[^>\s]*>|\b[a-z][a-z0-9+.-]*:\/\/[^\s<>]+|\bwww\.[^\s<>]+/gi

const FENCE = /^ {0,3}(`{3,}|~{3,})/

function linkProse(prose: string, refs: Refs): string {
  return prose.replace(refs.pattern, id => `[${id}](${refs.url(id)})`)
}

function linkLine(line: string, refs: Refs): string {
  let out = ''
  let last = 0
  for (const m of line.matchAll(SKIP)) {
    const at = m.index ?? 0
    out += linkProse(line.slice(last, at), refs)
    // a code span holding just a reference keeps its look and becomes the link
    const code = m[2]?.trim()
    out += code !== undefined && refs.whole.test(code) ? `[${m[0]}](${refs.url(code)})` : m[0]
    last = at + m[0].length
  }
  return out + linkProse(line.slice(last), refs)
}

/** The markdown with every reference outside code, links and URLs linked. */
export function linkify(markdown: string, refs: Refs): string {
  let fence: string | undefined
  return markdown
    .split('\n')
    .map(line => {
      const f = FENCE.exec(line)?.[1]
      if (fence !== undefined) {
        if (f && f[0] === fence[0] && f.length >= fence.length && line.trim() === f) {
          fence = undefined
        }
        return line
      }
      if (f) {
        fence = f
        return line
      }
      return linkLine(line, refs)
    })
    .join('\n')
}
