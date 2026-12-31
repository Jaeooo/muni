// The page that shows a book: it turns the file into HTML, lays it out in pages as wide as the
// screen, and tells the app where the reader is. The app injects it into a world of its own, so
// nothing in a book can reach it, and no script of a book ever runs.
import '../../src/tauri/node/globals'
import { toHtml } from 'hast-util-to-html'
import rehypeKatex from 'rehype-katex'
import rehypeRaw from 'rehype-raw'
import remarkGfm from 'remark-gfm'
import remarkMath from 'remark-math'
import remarkParse from 'remark-parse'
import remarkRehype from 'remark-rehype'
import { unified } from 'unified'
import type { Root } from 'hast'
import { convertToHtml, type OutlineEntry } from '../../src/main/convert'
import { decodeText } from '../../src/main/text-file'
import { fenceFrontMatter } from '../../src/renderer/src/markdown/front-matter'
import { FOLDER, setInput, written } from '../../src/tauri/node/fs'
import { Look, pathFrom } from './look'

export interface Style {
  /** In CSS pixels. */
  size: number
  serif: boolean
  theme: 'light' | 'sepia' | 'dark'
  /** An e-book in Muni's look instead of its own. */
  plain?: boolean
}

/** Where the reader is: the page, and the first letter on it for when the pages change. */
export interface Place {
  page: number
  pages: number
  letter: number
  /** How many pages later that letter is: a page of pictures alone, such as a cover, has none. */
  ahead?: number
}

interface Entry {
  title: string
  level: number
}

const markdown = unified()
  .use(remarkParse)
  .use(remarkGfm)
  .use(remarkMath)
  .use(remarkRehype, { allowDangerousHtml: true })
  .use(rehypeRaw)
  // WebKit draws MathML itself, so KaTeX's own fonts stay out of the app.
  .use(rehypeKatex, { output: 'mathml', strict: false })

const TYPES: Record<string, string> = {
  jpg: 'image/jpeg',
  jpeg: 'image/jpeg',
  png: 'image/png',
  gif: 'image/gif',
  webp: 'image/webp',
  svg: 'image/svg+xml'
}

const ACTIVE =
  'script,style,link,meta,base,iframe,frame,frameset,object,embed,applet,portal,form,template,audio,video,noscript,title'

/**
 * Leaves what is read: no scripts, and pictures from the book alone. Style attributes stay only on
 * what `styled` selects, which has been through `Look`.
 */
export function clean(body: HTMLElement, folder = FOLDER, styled = ''): void {
  const page = body.ownerDocument
  body.querySelectorAll(ACTIVE).forEach((element) => element.remove())
  // Many covers are a picture inside a drawing.
  body.querySelectorAll('svg').forEach((svg) => {
    const image = svg.querySelector('image')
    if (!image) return
    const img = page.createElement('img')
    img.setAttribute('src', image.getAttribute('href') ?? image.getAttribute('xlink:href') ?? '')
    svg.replaceWith(img)
  })
  body.querySelectorAll('*').forEach((element) => {
    for (const { name, value } of [...element.attributes])
      if (
        /^(on|srcset$|srcdoc$|background$)/i.test(name) ||
        (name === 'style' && !(styled && element.matches(styled))) ||
        /^\s*(java|vb)script:/i.test(value)
      )
        element.removeAttribute(name)
  })
  body.querySelectorAll('img').forEach((img) => {
    const src = img.getAttribute('src') ?? ''
    if (/^data:image\//i.test(src)) return
    const file = img.closest<HTMLElement>('[data-file]')?.dataset.file
    const path = pathFrom(file ? FOLDER + file : folder, src)
    const data = written.get(path)
    if (data) {
      const type = TYPES[/[^.]*$/.exec(path)![0].toLowerCase()] ?? ''
      img.src = URL.createObjectURL(new Blob([data as Uint8Array<ArrayBuffer>], { type }))
      return
    }
    // Not in the file: a picture beside a Markdown file, or one on the web.
    const label = page.createElement('span')
    label.className = 'no-picture'
    label.textContent = img.alt
    if (img.alt) img.replaceWith(label)
    else img.remove()
  })
}

/** The look of a book that was made for Muni, on top of the app's own; its style sheet says so. */
const OWN_LOOK = '/* muni-book */'

function ownLook(page: Document, folder: string): string {
  const href = page.querySelector('link[rel="stylesheet"]')?.getAttribute('href')
  const data = href && written.get(pathFrom(folder, href))
  const css = data ? new TextDecoder().decode(data) : ''
  return css.startsWith(OWN_LOOK) ? css : ''
}

/** The language that a book says it is in, by which its words are divided at the end of a line. */
function languageOf(kind: string): string {
  const data = kind === 'epub' && [...written].find(([path]) => path.endsWith('.opf'))?.[1]
  if (!data) return ''
  const [, language = ''] =
    /<dc:language[^>]*>\s*([\w-]+)/.exec(new TextDecoder().decode(data)) ?? []
  return language
}

const parse = (html: string): Document => new DOMParser().parseFromString(html, 'text/html')

/** The book as a page, and its own table of contents if it has one. */
async function read(name: string, data: Uint8Array): Promise<[Document, OutlineEntry[], string]> {
  const kind = /[^.]*$/.exec(name)![0].toLowerCase()
  if (kind === 'epub') {
    written.clear()
    setInput(data)
    const target = await convertToHtml(name, '')
    const page = parse(new TextDecoder().decode(written.get(target)))
    const outline = page.querySelector('meta[name="muni-outline"]')?.getAttribute('content')
    return [page, outline ? JSON.parse(outline) : [], target]
  }
  const text = decodeText(data)
  if (kind === 'txt') {
    const page = parse('')
    for (const line of text.split(/\r\n?|\n/)) {
      const p = page.createElement('p')
      p.textContent = line || '\u00a0'
      p.className = 'line'
      page.body.append(p)
    }
    return [page, [], FOLDER]
  }
  const tree = markdown.runSync(markdown.parse(fenceFrontMatter(text))) as Root
  return [parse(toHtml(tree)), [], FOLDER]
}

const book = (): HTMLElement => document.getElementById('book')!
let toc: (Entry & { target: Element })[] = []
/** The texts of the book in order, and how many letters come before each. */
let texts: Text[] = []
let before: number[] = []
let letters = 0
let place: Place = { page: 0, pages: 1, letter: 0 }

const width = (): number => document.documentElement.clientWidth
const countPages = (): number =>
  Math.max(1, Math.round(document.documentElement.scrollWidth / width()))
const pageAt = (left: number): number => Math.floor((left + scrollX + 1) / width())

function boxOf(text: Text, from = 0, to = text.length): DOMRect {
  const range = document.createRange()
  range.setStart(text, from)
  range.setEnd(text, to)
  return range.getBoundingClientRect()
}

/** The first number from 0 for which `test` holds; `end` if none. It holds for all after it. */
function first(end: number, test: (n: number) => boolean): number {
  let low = 0
  while (low < end) {
    const middle = (low + end) >> 1
    if (test(middle)) end = middle
    else low = middle + 1
  }
  return low
}

function letterOn(page: number): number {
  const reaches = (box: DOMRect): boolean => pageAt(box.right - 2) >= page
  const at = first(texts.length, (n) => reaches(boxOf(texts[n])))
  if (at === texts.length) return letters
  const text = texts[at]
  return before[at] + first(text.length - 1, (n) => reaches(boxOf(text, 0, n + 1)))
}

function pageOf(letter: number): number {
  const at = first(texts.length, (n) => before[n] + texts[n].length > letter)
  if (at === texts.length) return countPages() - 1
  const text = texts[at]
  // White space at the end of a line has no box.
  for (let n = letter - before[at]; n < text.length; n++) {
    const box = boxOf(text, n, n + 1)
    if (box.width) return pageAt(box.left)
  }
  return pageAt(boxOf(text).right - 2)
}

const placeOn = (page: number): Place => {
  const letter = letterOn(page)
  return { page, pages: countPages(), letter, ahead: pageOf(letter) - page }
}

/** The page of a place after the pages changed. */
const pageOfPlace = ({ letter, ahead = 0 }: Place): number => pageOf(letter) - ahead

const post = (message: unknown): void => {
  const { webkit } = window as unknown as {
    webkit?: { messageHandlers: { muni: { postMessage: (message: unknown) => void } } }
  }
  webkit?.messageHandlers.muni.postMessage(message)
}

/** `kept` is the place to go back to if the pages change again. */
function show(page: number, kept?: Place): void {
  const pages = countPages()
  page = Math.min(Math.max(page, 0), pages - 1)
  scrollTo({ left: page * width(), behavior: 'instant' })
  place = kept ? { ...kept, page, pages } : placeOn(page)
  post({ place })
}

const pageOfElement = (element: Element): number =>
  pageAt((element.getClientRects()[0] ?? element.getBoundingClientRect()).left)

/** The page that each entry of the contents is on, which changes with the letters and the screen. */
const tellStarts = (): void => post({ starts: toc.map(({ target }) => pageOfElement(target)) })

/** How much wider than its room each element is, 1 being as wide. */
function crowding(elements: Element[], widthOf: (element: Element) => number): number[] {
  return elements.map((element) => {
    let block = element.parentElement!
    while (getComputedStyle(block).display.startsWith('inline')) block = block.parentElement!
    const { paddingLeft, paddingRight } = getComputedStyle(block)
    return (
      widthOf(element) / (block.clientWidth - parseFloat(paddingLeft) - parseFloat(paddingRight))
    )
  })
}

/** The boxes around a formula may be narrower or wider than what is in them: this takes it all. */
function formulaWidth(math: Element): number {
  const parts = [...math.querySelectorAll('mi,mn,mo,mtext,mspace,.boxed')].map((part) =>
    part.getBoundingClientRect()
  )
  return Math.max(...parts.map((b) => b.right)) - Math.min(...parts.map((b) => b.left))
}

const tableWidth = (table: Element): number => table.getBoundingClientRect().width

const sizeOf = (element: Element): number => parseFloat(getComputedStyle(element).fontSize)

/** The sizes that a book gives to a table or a formula itself. */
const ownSizes = new WeakMap<Element, string>()

/**
 * WebKit cuts a grid or a row of boxes in two at the end of a page, through its letters, and leaves
 * a heading there alone, whatever the book says. reader.css keeps both together by these classes.
 */
function hold(): void {
  for (const element of book().querySelectorAll(':not(svg *, math, math *)')) {
    const style = getComputedStyle(element)
    if (/^(grid|flex)$/.test(style.display)) element.classList.add('whole')
    // shortcut: a heading with a ground or padding below may still end a page; needs a box around it.
    if (
      style.breakAfter === 'avoid' &&
      style.display === 'block' &&
      style.backgroundColor === 'rgba(0, 0, 0, 0)' &&
      !parseFloat(style.paddingBottom) &&
      getComputedStyle(element, '::after').content === 'none'
    )
      element.classList.add('held')
  }
}

/** Formulas do not break into lines: they, and the tables they are in, shrink to the page. */
function fit(): void {
  const tables = [...book().querySelectorAll('table')]
  const formulas = [...book().querySelectorAll<HTMLElement>('math')]
  const whole = [...book().querySelectorAll<HTMLElement>('.whole')]
  for (const { style } of whole) style.display = ''
  for (const element of [...tables, ...formulas]) {
    const { style } = element
    if (!ownSizes.has(element)) ownSizes.set(element, style.fontSize)
    style.fontSize = ownSizes.get(element)!
    style.overflowWrap = ''
  }
  // One long page of the same width: what is cut by the end of a page measures wrong.
  const { style: root } = document.documentElement
  root.columnWidth = 'auto'
  // Twice, as the space around cells and signs does not shrink with the letters.
  const shrink = (
    elements: HTMLElement[],
    widthOf: (element: Element) => number,
    size: number,
    least: number
  ): void => {
    const scale = elements.map(() => 1)
    const sizes = elements.map((element) =>
      styled() ? sizeOf(element) / sizeOf(element.parentElement!) : size
    )
    for (let turn = 0; turn < 2; turn++)
      crowding(elements, widthOf).forEach((by, i) => {
        if (by <= 1.001) return
        scale[i] = Math.max(least, (scale[i] / by) * 0.98)
        elements[i].style.fontSize = `${sizes[i] * scale[i]}em`
      })
  }
  shrink(tables, tableWidth, 0.82, 0.6)
  // Still too wide with small letters: words break, too.
  crowding(tables, tableWidth).forEach((by, i) => {
    if (by > 1.001) tables[i].style.overflowWrap = 'anywhere'
  })
  // Down to letters of 9 pixels.
  const size = parseFloat(root.getPropertyValue('--size'))
  shrink(formulas, formulaWidth, 1, Math.min(0.4, 9 / size))
  // Longer than a page, it has to break somewhere: its parts go below each other.
  const { paddingTop, paddingBottom } = getComputedStyle(document.documentElement)
  const room = innerHeight - parseFloat(paddingTop) - parseFloat(paddingBottom)
  const long = whole.filter((element) => element.offsetHeight > room)
  for (const { style } of long) style.display = 'block'
  root.columnWidth = ''
}

let shownWidth = 0
let shownHeight = 0
let settle: ReturnType<typeof setTimeout> | undefined
/** The pages were counted again, and the reader has not touched them since. */
let untouched = false

/** After the pages changed: back to the letter that was first, which stays the one to go back to. */
const again = (): void => {
  fit()
  shownWidth = width()
  shownHeight = innerHeight
  untouched = true
  show(pageOfPlace(place), place)
  tellStarts()
}

/** Whether the book is in its own look. */
const styled = (): boolean => document.documentElement.classList.contains('look')

/** By how much the letters of a book are to grow so that its text has the size the reader chose. */
let scale = 1

function setStyle({ size, serif, theme }: Style): void {
  const root = document.documentElement
  root.style.setProperty('--size', `${size * scale}px`)
  root.dataset.theme = theme
  root.classList.toggle('serif', serif)
}

/**
 * The font is in many files. All that the text needs come before it is laid out: one by one, each
 * would lay out the whole book again.
 */
const loaded = async (serif: boolean, text: string): Promise<void> => {
  if (!serif) return
  const letters = [...new Set(text)].join('')
  await document.fonts.load('16px "Noto Serif KR Variable"', letters).catch(() => [])
}

/** A book may set all its text in small letters: how much smaller than `size` most of it is. */
function smaller(size: number): number {
  const counts = new Map<number, number>()
  book()
    .querySelectorAll(':not(svg, svg *, math, math *, pre, pre *)')
    .forEach((element) => {
      let count = 0
      for (const node of element.childNodes)
        if (node instanceof Text) count += node.data.trim().length
      if (!count) return
      const own = Math.round(sizeOf(element) * 10) / 10
      counts.set(own, (counts.get(own) ?? 0) + count)
    })
  const [[most] = [size]] = [...counts].sort(([, a], [, b]) => b - a)
  return Math.min(Math.max(size / most, 0.5), 2)
}

/** How the book looks on the shelf: the picture it begins with, if it does. */
interface Cover {
  picture?: string
}

function beginning(): Cover {
  const img = book().querySelector('img')
  const early =
    img && (!texts[0] || img.compareDocumentPosition(texts[0]) & Node.DOCUMENT_POSITION_FOLLOWING)
  if (early && img.naturalWidth) {
    const canvas = document.createElement('canvas')
    canvas.width = 300
    canvas.height = Math.round((300 * img.naturalHeight) / img.naturalWidth)
    const paper = canvas.getContext('2d')!
    paper.fillStyle = '#fff'
    paper.fillRect(0, 0, canvas.width, canvas.height)
    paper.drawImage(img, 0, 0, canvas.width, canvas.height)
    return { picture: canvas.toDataURL('image/jpeg', 0.7) }
  }
  return {}
}

/** For the UI test: how far a book that is being opened has come, and when. */
const step = (name: string): void => post({ step: `${name} ${Math.round(performance.now())}` })

/** Its size is known, or it will not come. */
const arrived = (img: HTMLImageElement): Promise<unknown> | undefined =>
  img.complete
    ? undefined
    : new Promise((done) => {
        img.addEventListener('load', done)
        img.addEventListener('error', done)
      })

/** `look`: the book has one of its own, which `Style.plain` turns off. */
interface Opened {
  toc: Entry[]
  cover: Cover
  look: boolean
}

/** What is open. `plain`: in Muni's look though it has its own; nothing if it has none. */
let shown: { name: string; url: string; plain?: boolean } | undefined

export async function open(
  name: string,
  url: string,
  style: Style,
  saved?: Place
): Promise<Opened> {
  const data = new Uint8Array(await (await fetch(url)).arrayBuffer())
  step('reading')
  const [page, outline, target] = await read(name, data)
  const isBook = /\.epub$/i.test(name)
  const made = ownLook(page, target)
  const look = new Look(Boolean(style.plain))
  if (isBook && !made) page.querySelectorAll<HTMLElement>('.chapter').forEach((c) => look.add(c))
  const keeps = !look.empty && !style.plain
  const root = document.documentElement
  root.lang = languageOf(/[^.]*$/.exec(name)![0].toLowerCase())
  document.getElementById('look')!.textContent = made || String(look)
  document.querySelector<HTMLLinkElement>('#muni')!.disabled = keeps
  root.classList.toggle('look', keeps)
  root.classList.toggle('book', isBook && !made && !keeps)
  clean(page.body, target, made ? '' : keeps ? '*' : 'svg, svg *')
  scale = 1
  setStyle(style)
  step('fonts')
  await loaded(style.serif, page.body.textContent!)
  step('placing')
  // Nothing to count until the new text is there.
  texts = []
  book().replaceChildren(...page.body.childNodes)
  // A cover fills its page.
  const first = book().querySelector('section.chapter img')
  if (
    first &&
    !first.closest('section.chapter')!.textContent!.trim() &&
    !first.closest('section.chapter + section.chapter')
  )
    first.classList.add('cover')
  step('pictures')
  await Promise.all([...book().querySelectorAll('img')].map(arrived))
  if (keeps) {
    scale = smaller(style.size)
    setStyle(style)
  }
  step('fitting')
  hold()
  fit()
  step('contents')

  const own = outline.flatMap(([title, level, chapter, fragment]) => {
    const target = inChapter(chapter, fragment)
    return target ? [{ title, level, target }] : []
  })
  toc = own.length
    ? own
    : [...book().querySelectorAll('h1,h2,h3')].map((target) => ({
        title: target.textContent!.replace(/\s+/g, ' ').trim(),
        level: Number(target.tagName[1]),
        target
      }))
  toc = toc.filter(({ title }) => title)

  step('letters')
  const walker = document.createTreeWalker(book(), NodeFilter.SHOW_TEXT)
  texts = []
  before = []
  letters = 0
  while (walker.nextNode()) {
    const text = walker.currentNode as Text
    if (!text.data.trim() || !boxOf(text).width) continue
    texts.push(text)
    before.push(letters)
    letters += text.length
  }
  shownWidth = width()
  shownHeight = innerHeight
  step(`page of ${innerWidth} x ${innerHeight}, ${texts.length} texts,`)
  // The same pages as last time: the page itself, since one of pictures alone has no letter.
  if (saved && saved.pages === countPages()) show(saved.page, saved)
  else show(saved ? pageOfPlace(saved) : 0)
  tellStarts()
  step('cover')
  const cover = beginning()
  step('done')
  shown = { name, url, plain: look.empty ? undefined : !keeps }
  return { toc: toc.map(({ title, level }) => ({ title, level })), cover, look: !look.empty }
}

let styling: Promise<unknown> = Promise.resolve()

/** One after the other: another look opens the book again. */
export function restyle(style: Style): Promise<void> {
  const next = styling.then(async () => {
    const { name, url, plain } = shown!
    if (plain !== undefined && plain !== Boolean(style.plain)) {
      await open(name, url, style, place)
      return
    }
    await loaded(style.serif, book().textContent!)
    setStyle(style)
    again()
  })
  styling = next.catch(() => {})
  return next
}

function inChapter(chapter: number, fragment: string): Element | null {
  const section = document.getElementById(`muni-chapter-${chapter}`)
  return (fragment && section?.querySelector(`[id="${CSS.escape(fragment)}"]`)) || section
}

const showElement = (element: Element): void => show(pageOfElement(element))

export const go = (entry: number): void => showElement(toc[entry].target)

let selected = 0
document.addEventListener('selectionchange', () => {
  // The tap that lets go of a selection comes after the selection is gone.
  selected = getSelection()?.isCollapsed === false ? Infinity : selected && Date.now()
})

/** Straight to a page, from the slider. The page draws it before it moves there. */
export const jump = (page: number): void => {
  untouched = false
  show(page)
}

/** The app turns to a page: its place at once, for a screen turned on its side on the way there. */
export function turning(page: number): void {
  untouched = false
  place = placeOn(page)
}

/** Whether a tap there is for a link or a selection, and not for the page. */
export const isTaken = (x: number, y: number): boolean =>
  Date.now() - selected < 500 || Boolean(document.elementFromPoint(x, y)?.closest('a[href]'))

addEventListener('click', (event) => {
  const href = (event.target as Element).closest?.('a[href]')?.getAttribute('href')
  if (!href) return
  event.preventDefault()
  if (/^(https?|mailto):/i.test(href)) return post({ link: href })
  if (!href.startsWith('#')) return
  let id = href.slice(1)
  try {
    id = decodeURIComponent(id)
  } catch {
    // As it is written.
  }
  const chapter = /^muni-chapter-(\d+):(.*)$/.exec(id)
  const target = chapter
    ? inChapter(Number(chapter[1]), chapter[2])
    : document.getElementById(id) || document.getElementById(`user-content-${id}`)
  if (target) showElement(target)
})

addEventListener('touchstart', () => (untouched = false), { passive: true })

addEventListener('scroll', () => {
  clearTimeout(settle)
  settle = setTimeout(() => {
    // A turned screen scrolls too, before the pages are counted again.
    if (width() !== shownWidth || innerHeight !== shownHeight) return
    const page = Math.round(scrollX / width())
    if (page !== place.page && untouched) {
      // At the end of turning the screen, iOS may move the page by itself. Back, but only once.
      untouched = false
      return show(place.page, place)
    }
    if (page !== place.page) place = placeOn(page)
    // Even if it is the same: the app counts ahead when a tap turns the page.
    post({ place })
  }, 100)
})

// Not the resize event: the room for the notch may come after the book is laid out, and moves the
// text without a change of the window.
new ResizeObserver(() => {
  if (!texts.length) return
  again()
  post({ ready: true })
  step(`again ${place.pages} pages`)
}).observe(document.documentElement)
