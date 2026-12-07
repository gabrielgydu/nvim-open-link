// Turns issue references (ENG-123) in markdown into links, leaving code,
// links and URLs as they are.

export type Refs = {
  /** Matches every reference, each as a whole word, for the configured keys. */
  pattern: RegExp
  /** Matches a string that is one reference and nothing else. */
  whole: RegExp
  /** The URL a reference opens. */
  url: (id: string) => string
}

/** A URL template the refs take: http(s), with %s where the reference goes. */
export function isTemplate(url: string): boolean {
  return /^https?:\/\//.test(url) && url.includes('%s')
}

/**
 * The refs the options describe, or undefined when they describe none: no
 * keys, or an issue URL that is not a template. With a project URL template,
 * Linear's project IDs (P-ENG-12) for the same keys are references too.
 */
export function parseRefs(keys: string, url: string, projectUrl = ''): Refs | undefined {
  const list = keys.split(/[\s,]+/).filter(k => /^[A-Za-z][A-Za-z0-9]*$/.test(k))
  if (list.length === 0 || !isTemplate(url)) {
    return undefined
  }
  const fill = (template: string, id: string) => template.split('%s').join(id)
  const key = `(?:${list.join('|')})-\\d+`
  const projects = isTemplate(projectUrl)
  const project = new RegExp(`^P-${key}$`)
  const ref = projects ? `(?:P-)?${key}` : key
  return {
    pattern: new RegExp(`(?<![\\w-])${ref}(?!\\w)`, 'g'),
    whole: new RegExp(`^${ref}$`),
    url: id => (projects && project.test(id) ? fill(projectUrl, id) : fill(url, id)),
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
