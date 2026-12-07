import type { Register } from 'claude-code'
import { linkify, parseRefs } from './linkify'

// Draws issue references in Claude's replies as links; the stored message
// keeps the text as written. Ctrl+click opens a link in the terminal.
export const register: Register = (on, options) => {
  const keys = String(options.keys ?? '')
  const url = String(options.url ?? '')
  const refs = parseRefs(keys, url)

  if (!refs) {
    if (keys.trim() !== '' || url.trim() !== '') {
      on('session.start', async ($, e, next) => {
        const result = await next(e)
        $.ui.toast('issue-links: set both keys (ENG, OPS) and a URL with %s (https://…/issue/%s) in /config')
        return result
      })
    }
    return
  }

  on('ui.render', { component: 'AssistantMessage' }, ($, e, next) => {
    const text = linkify(e.props.text, refs)
    return text === e.props.text ? next(e) : next({ ...e, props: { ...e.props, text } })
  })
}
