import type { Register } from 'claude-code'
import { isTemplate, linkify, parseRefs } from './linkify'

// Draws issue references in Claude's replies as links; the stored message
// keeps the text as written. Ctrl+click opens a link in the terminal.
export const register: Register = (on, options) => {
  const keys = String(options.keys ?? '')
  const url = String(options.url ?? '')
  const projectUrl = String(options.projectUrl ?? '')
  const refs = parseRefs(keys, url, projectUrl)

  const problem = !refs
    ? keys.trim() !== '' || url.trim() !== '' || projectUrl.trim() !== ''
      ? 'set both keys (ENG, OPS) and a URL with %s (https://…/issue/%s) in /config'
      : undefined
    : projectUrl.trim() !== '' && !isTemplate(projectUrl)
      ? 'the project URL needs to be https:// with %s; project IDs stay text'
      : undefined
  if (problem) {
    on('session.start', async ($, e, next) => {
      const result = await next(e)
      $.ui.toast(`issue-links: ${problem}`)
      return result
    })
  }
  if (!refs) {
    return
  }

  on('ui.render', { component: 'AssistantMessage' }, (_, e, next) => {
    const text = linkify(e.props.text, refs)
    return text === e.props.text ? next(e) : next({ ...e, props: { ...e.props, text } })
  })
}
