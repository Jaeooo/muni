// The look that an e-book brings: its style sheets, made to fit pages of any size, the reader's own
// font and letters, and a dark screen. All chapters are in one page, so each sheet is held to the
// chapters that ask for it.
import { FOLDER, written } from '../../src/tauri/node/fs'

const fileOf = (path: string): string => {
  const data = written.get(path)
  return data ? new TextDecoder().decode(data) : ''
}

/** `src` as a path in the book, which is what the converter wrote its files under. */
export function pathFrom(folder: string, src: string): string {
  try {
    return decodeURIComponent(new URL(src, `book://x${encodeURI(folder)}`).pathname)
  } catch {
    return ''
  }
}

/** The sheets that a sheet of the book takes in are put in their places. */
function sheetAt(path: string, depth = 0): string {
  if (depth > 4) return ''
  return fileOf(path).replace(
    /@import\s+(?:url\(\s*)?["']?([^"')\s;]+)["']?\s*\)?[^;]*;/gi,
    (_, src: string) => sheetAt(pathFrom(path, src), depth + 1)
  )
}

/** Lengths that do not grow with the letters, in pixels. */
const PIXELS: Record<string, number> = {
  px: 1,
  pt: 4 / 3,
  pc: 16,
  in: 96,
  cm: 96 / 2.54,
  mm: 96 / 25.4,
  q: 96 / 101.6
}
const FIXED = /(?<![\w.#-])(\d*\.?\d+)(px|pt|pc|in|cm|mm|q)(?![\w%-])/gi
const WORDS: Record<string, number> = {
  'xx-small': 9,
  'x-small': 10,
  small: 13,
  medium: 16,
  large: 18,
  'x-large': 24,
  'xx-large': 32,
  'xxx-large': 48
}
const units = (pixels: number): string => `calc(${+pixels.toFixed(3)} * var(--unit))`
const grows = (value: string): string =>
  value in WORDS
    ? units(WORDS[value])
    : value.replace(FIXED, (_, n: string, unit: string) => units(+n * PIXELS[unit.toLowerCase()]))

const paint = document.createElement('canvas').getContext('2d', { willReadFrequently: true })!

/** The color as it is on a dark page: light for dark, the hue kept. Nothing if it is clear. */
function inTheDark(color: string): string | undefined {
  // What it does not know leaves the one before.
  paint.fillStyle = '#010203'
  paint.fillStyle = color
  const found = String(paint.fillStyle)
  if (found === '#010203') return undefined
  const [r, g, b, alpha = 1] = found.startsWith('#')
    ? [1, 3, 5].map((at) => parseInt(found.slice(at, at + 2), 16))
    : (found.match(/[\d.]+/g) ?? []).map(Number)
  if (!alpha) return undefined
  const [red, green, blue] = [r, g, b].map((part) =>
    part > 10 ? ((part / 255 + 0.055) / 1.055) ** 2.4 : part / 3295
  )
  // Oklab, in which colors of the same lightness look equally light.
  const l = Math.cbrt(0.4122214708 * red + 0.5363325363 * green + 0.0514459929 * blue)
  const m = Math.cbrt(0.2119034982 * red + 0.6806995451 * green + 0.1073969566 * blue)
  const s = Math.cbrt(0.0883024619 * red + 0.2817188376 * green + 0.6299787005 * blue)
  const light = 0.2104542553 * l + 0.793617785 * m - 0.0040720468 * s
  const a = 1.9779984951 * l - 2.428592205 * m + 0.4505937099 * s
  const by = 0.0259040371 * l + 0.7827717662 * m - 0.808675766 * s
  // White becomes the ground of the dark page (#121212), and black its ink (#dedede).
  const dark = 0.18 + 0.72 * (1 - light ** 1.5)
  return `oklab(${[dark, a, by].map((n) => n.toFixed(3)).join(' ')} / ${alpha})`
}

/** One book's look while it is put together. */
export class Look {
  /** For each color of the book its name, by which it is another one in the dark. */
  private colors = new Map<string, string>()
  private css: string[] = []
  private sheets = new Map<string, number>()

  /** `drawings`: only the look of the drawings, for a text in Muni's look. */
  constructor(private drawings: boolean) {}

  /** Takes in what a chapter asks for: in the head of its file, on its body, and inside. */
  add(chapter: HTMLElement): void {
    const path = FOLDER + (chapter.dataset.file ?? '')
    const [, head, attributes = ''] = /^([\s\S]*?)(?:<body\b([^>]*)>|$)/i.exec(fileOf(path))!
    const sheets: string[] = []
    for (const [tag, inside] of head.matchAll(
      /<link\b[^>]*>|<style\b[^>]*>([\s\S]*?)<\/style>/gi
    )) {
      if (inside !== undefined) sheets.push(inside)
      else if (/\brel\s*=\s*["']?stylesheet/i.test(tag)) {
        const [, , href] = /\bhref\s*=\s*(["'])(.*?)\1/i.exec(tag) ?? []
        if (href) sheets.push(sheetAt(pathFrom(path, href)))
      }
    }
    chapter.querySelectorAll('style').forEach((style) => sheets.push(style.textContent!))
    chapter.dataset.look = sheets.map((css) => this.sheet(css)).join(' ')

    const holder = new DOMParser().parseFromString(`<div ${attributes}></div>`, 'text/html').body
      .firstElementChild as HTMLElement | null
    if (holder?.className) chapter.classList.add(...holder.classList)
    if (holder?.style.length) chapter.style.cssText = holder.style.cssText
    for (const element of [chapter, ...chapter.querySelectorAll<HTMLElement>('[style]')])
      if (element.style?.length) this.fit(element.style)
    chapter.querySelectorAll('[bgcolor]').forEach((cell) => cell.removeAttribute('bgcolor'))
    chapter.querySelectorAll('svg').forEach((svg) => {
      // A formula takes the color of the text; a drawing has its own, or black for want of one.
      const own = /\b(fill|stroke)\s*[=:]\s*["']?\s*(?!currentcolor|none|inherit|["';])/i
      if (own.test(svg.outerHTML) || !/currentcolor/i.test(svg.outerHTML)) {
        svg.classList.add('drawing')
        // Its letters would take the size of the text around it.
        if (svg.querySelector('text') && !/(ex|em)$/.test(svg.getAttribute('width') ?? ''))
          svg.style.fontSize ||= '16px'
      }
    })
  }

  /** Whether the book has a look at all. */
  get empty(): boolean {
    return !this.css.length
  }

  toString(): string {
    const all = (value: (color: string) => string): string =>
      [...this.colors].map(([color, name]) => `${name}:${value(color)}`).join(';')
    return [
      `:root,svg{${all((color) => color)}}`,
      `:root[data-theme='dark']{${all((color) => inTheDark(color)!)}}`,
      ...this.css
    ].join('\n')
  }

  /** The number of a sheet, which the chapters that use it carry. */
  private sheet(source: string): number {
    const known = this.sheets.get(source)
    if (known !== undefined) return known
    const number = this.sheets.size
    this.sheets.set(source, number)
    const sheet = new CSSStyleSheet()
    sheet.replaceSync(
      source
        .replace(/<!\[CDATA\[|\]\]>|<!--|-->/g, '')
        .replace(/@(namespace|charset)[^;]*;/gi, '')
        // The page is read as HTML, which has no name spaces.
        .replace(/\[\s*epub\|type/gi, '[epub\\:type')
    )
    const css = this.rules(sheet.cssRules, `[data-look~="${number}"]`)
    if (css) this.css.push(css)
    return number
  }

  /** Fonts and the size of the paper are left out: the reader and the screen have them. */
  private rules(rules: CSSRuleList, scope: string): string {
    return [...rules]
      .map((rule) => {
        if (rule instanceof CSSStyleRule) {
          this.fit(rule.style)
          const { cssText } = rule.style
          return cssText && `${scoped(rule.selectorText, scope, this.drawings)}{${cssText}}`
        }
        const inside =
          rule instanceof CSSMediaRule
            ? `@media ${rule.media.mediaText}`
            : rule instanceof CSSSupportsRule && `@supports ${rule.conditionText}`
        if (!inside) return ''
        const css = this.rules((rule as CSSGroupingRule).cssRules, scope)
        return css && `${inside}{${css}}`
      })
      .filter(Boolean)
      .join('\n')
  }

  /** What would move the pages goes; sizes, fonts and colors follow the reader's own. */
  private fit(style: CSSStyleDeclaration): void {
    for (const name of [...style]) {
      const value = style.getPropertyValue(name)
      const set = (to: string): void =>
        to === value ? undefined : style.setProperty(name, to, style.getPropertyPriority(name))
      if (
        /url\(|\d(d|s|l)?v(w|h|min|max|i|b)\b/i.test(value) ||
        /^(column|min-(width|height|inline-size|block-size)$)/.test(name) ||
        (/^overflow(-[xy])?$/.test(name) && value !== 'visible') ||
        (name === 'position' && /fixed|sticky/.test(value)) ||
        (name === 'height' && /\d(px|pt|pc|in|cm|mm|q)$/i.test(value))
      )
        style.removeProperty(name)
      else if (name === 'font-size' || name === 'line-height') set(grows(value))
      // shortcut: a sign that only the book's own font has is lost; load its fonts when missed.
      else if (name === 'font-family') {
        if (!/mono|courier|consolas|menlo|var\(/i.test(value)) set(`var(--font, ${value})`)
      } else if (/^(max-)?width$/.test(name) && /^[\d.]+[a-z]+$/i.test(value)) {
        set(`min(${value}, 100%)`)
        // Its padding is not to reach beyond the page.
        style.setProperty('box-sizing', 'border-box')
      } else if (/color$|^background-image$/.test(name))
        set(
          value.replace(/^[a-z]+$|rgba?\([^)]*\)|#[\da-f]+/gi, (color) => {
            if (!this.colors.has(color)) {
              if (!/^(currentcolor|inherit|none)$/i.test(color) && inTheDark(color))
                this.colors.set(color, `--color-${this.colors.size}`)
              else return color
            }
            return `var(${this.colors.get(color)})`
          })
        )
    }
  }
}

/** Only for the chapters of `scope`, or the drawings in them, and as strong as before. */
function scoped(selectors: string, scope: string, drawings: boolean): string {
  return selectors
    .split(/,(?![^(]*\))/)
    .map((selector) => {
      const [, main, last = ''] = /^\s*(.*?)\s*(::[\w-]+(?:\([^)]*\))?)?$/.exec(selector)!
      // A chapter stands for the body of its file.
      const inPage = main
        .replace(/(?<![\w.#-])(?:html|:root)[\w.#-]*\s*>?\s*(?=body\b)/gi, '')
        .replace(/(?<![\w.#="'-])(?:(?:html|body)(?![\w-])|:root)/gi, ':where(.chapter)')
      return `${inPage}:where(${scope},${scope} *)${drawings ? ':where(svg,svg *)' : ''}${last}`
    })
    .join(',')
}
