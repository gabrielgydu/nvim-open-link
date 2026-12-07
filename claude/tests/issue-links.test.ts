import type { On } from 'claude-code'
import { expect, test, type Engine } from 'claude-code/testing'
import { linkify, parseRefs } from '../hooks/linkify'

const OPTIONS = { keys: 'ENG, OPS', url: 'https://linear.app/acme/issue/%s' }
const refs = parseRefs(OPTIONS.keys, OPTIONS.url)!
const link = (id: string) => `[${id}](https://linear.app/acme/issue/${id})`

const cases: [string, string, string][] = [
  ['a reference alone', 'ENG-100', link('ENG-100')],
  ['in parentheses', '- Save button (ENG-103): she gives', `- Save button (${link('ENG-103')}): she gives`],
  ['before a comma', '(ENG-102, Sam\'s)', `(${link('ENG-102')}, Sam's)`],
  ['the second key', 'OPS-1.', `${link('OPS-1')}.`],
  ['bold', '**ENG-7**', `**${link('ENG-7')}**`],
  ['several on a line', 'ENG-1 and OPS-2', `${link('ENG-1')} and ${link('OPS-2')}`],
  ['a code span holding just a reference', 'see `ENG-7` now', `see [\`ENG-7\`](https://linear.app/acme/issue/ENG-7) now`],
  ['a code span holding more is code', '`git switch ENG-7-fix`', '`git switch ENG-7-fix`'],
  ['a markdown link stays', '[ENG-1](https://x.org/a) ENG-2', `[ENG-1](https://x.org/a) ${link('ENG-2')}`],
  ['a link target stays', '[issue](https://linear.app/acme/issue/ENG-1)', '[issue](https://linear.app/acme/issue/ENG-1)'],
  ['a bare url stays', 'https://linear.app/acme/issue/ENG-1/slug', 'https://linear.app/acme/issue/ENG-1/slug'],
  ['an autolink stays', '<https://linear.app/acme/issue/ENG-1>', '<https://linear.app/acme/issue/ENG-1>'],
  ['a prefixed key is not a reference', 'FOO-ENG-12', 'FOO-ENG-12'],
  ['a key glued to a word is not one', 'XENG-12 ENG-12a eng-12', 'XENG-12 ENG-12a eng-12'],
  ['other keys are not references', 'UTF-8, SHA-256, GPT-4', 'UTF-8, SHA-256, GPT-4'],
  ['a branch name', 'feature/ENG-12-fix', `feature/${link('ENG-12')}-fix`],
  ['a table cell', '| ENG-3 | done |', `| ${link('ENG-3')} | done |`],
]

for (const [name, input, want] of cases) {
  test(`linkify: ${name}`, () => {
    expect(linkify(input, refs)).toBe(want)
  })
}

test('linkify: fenced code is left alone, prose around it is linked', () => {
  const md = ['ENG-1', '```ts', 'const id = "ENG-2"', '```', 'ENG-3', '~~~~', 'ENG-4', '~~~', 'ENG-5', '~~~~'].join('\n')
  const want = [link('ENG-1'), '```ts', 'const id = "ENG-2"', '```', link('ENG-3'), '~~~~', 'ENG-4', '~~~', 'ENG-5', '~~~~'].join('\n')
  expect(linkify(md, refs)).toBe(want)
})

const PROJECTS = { ...OPTIONS, projectUrl: 'https://linear.app/acme/search?q=%s' }
const withProjects = parseRefs(PROJECTS.keys, PROJECTS.url, PROJECTS.projectUrl)!
const project = (id: string) => `[${id}](https://linear.app/acme/search?q=${id})`

const projectCases: [string, string, string][] = [
  ['a project ID with a quoted name', '(P-ENG-44, "Shared Test Environment")', `(${project('P-ENG-44')}, "Shared Test Environment")`],
  ['a project ID beside an issue', 'P-OPS-2 and ENG-2', `${project('P-OPS-2')} and ${link('ENG-2')}`],
  ['a code span holding a project ID', '`P-ENG-44`', `[\`P-ENG-44\`](https://linear.app/acme/search?q=P-ENG-44)`],
  ['another prefix is not a project', 'Q-ENG-44 XP-ENG-44', 'Q-ENG-44 XP-ENG-44'],
]

for (const [name, input, want] of projectCases) {
  test(`linkify with projects: ${name}`, () => {
    expect(linkify(input, withProjects)).toBe(want)
  })
}

test('linkify without a project URL: a project ID stays text, not its issue', () => {
  expect(linkify('(P-ENG-44, "Shared Test Environment")', refs)).toBe('(P-ENG-44, "Shared Test Environment")')
})

test('linkify: a key that is P is still an issue key', () => {
  const p = parseRefs('P, ENG', OPTIONS.url, PROJECTS.projectUrl)!
  expect(linkify('P-12 and P-P-12', p)).toBe(`${link('P-12')} and ${project('P-P-12')}`)
})

test('parseRefs: no keys, or a URL with no %s or not http, describes nothing', () => {
  expect(parseRefs('', OPTIONS.url)).toBeUndefined()
  expect(parseRefs('ENG', 'https://linear.app/acme/issue/')).toBeUndefined()
  expect(parseRefs('ENG', 'javascript:alert(%s)')).toBeUndefined()
  expect(parseRefs('ENG', OPTIONS.url)).toBeDefined()
  expect(parseRefs('ENG', OPTIONS.url, 'https://linear.app/acme/search')).toBeDefined()
})

const MESSAGE = {
  plugin: 'issue-links',
  surface: 'terminal',
  component: 'AssistantMessage',
} as const

// The text a reply reaches the engine with: the test's own hook sits beneath
// the plugin's and records what the plugin passed on.
async function drawnText($: Engine, on: On, text: string): Promise<string | undefined> {
  let seen: string | undefined
  on('ui.render', { component: 'AssistantMessage' }, (_, e, next) => {
    seen = e.props.text
    return next(e)
  })
  const ui = await $.ui.mount({ ...MESSAGE, props: { text, isFirstOfReply: true } })
  await ui.unmount()
  return seen
}

test('a reply with a reference is drawn with the link', { options: OPTIONS }, async ($, on) => {
  expect(await drawnText($, on, 'Save button (ENG-103): done')).toBe(`Save button (${link('ENG-103')}): done`)
})

test('a reply without one is drawn as it is', { options: OPTIONS }, async ($, on) => {
  expect(await drawnText($, on, 'UTF-8 only')).toBe('UTF-8 only')
})

test('with no options set, nothing is rewritten', async ($, on) => {
  expect(await drawnText($, on, 'ENG-1')).toBe('ENG-1')
})

test('a reply with a project ID is drawn with the project link', { options: PROJECTS }, async ($, on) => {
  expect(await drawnText($, on, '(P-ENG-44, "Test env")')).toBe(`(${project('P-ENG-44')}, "Test env")`)
})
