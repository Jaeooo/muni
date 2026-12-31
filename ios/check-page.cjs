// Checks the page of the iOS app in Electron: `electron ios/check-page.cjs [folder for pictures]`.
// Its engine is Chromium, not the WebKit of an iPhone; the UI test covers that one.
const assert = require('node:assert/strict')
const { mkdtempSync, readFileSync, writeFileSync } = require('node:fs')
const { tmpdir } = require('node:os')
const { extname, join } = require('node:path')
const { app, BrowserWindow, protocol } = require('electron')
const { epub, write } = require('./samples.cjs')

const temp = mkdtempSync(join(tmpdir(), 'muni-ios-'))
app.setPath('userData', join(temp, 'data'))
protocol.registerSchemesAsPrivileged([
  { scheme: 'muni', privileges: { standard: true, supportFetchAPI: true } }
])
const web = join(__dirname, 'build/web')
const pictures = process.argv[2]
const TYPES = { '.html': 'text/html', '.css': 'text/css', '.woff2': 'font/woff2' }
const STYLE = { size: 18, serif: false, theme: 'light' }

async function main() {
  const samples = join(temp, 'samples')
  await write(samples)
  writeFileSync(join(samples, 'long.epub'), await epub(40, 120))
  let book
  protocol.handle('muni', ({ url }) => {
    const path = decodeURIComponent(new URL(url).pathname)
    const file = path === '/book' ? book : join(web, path)
    return new Response(readFileSync(file), {
      headers: { 'content-type': TYPES[extname(file)] ?? 'application/octet-stream' }
    })
  })
  const window = new BrowserWindow({
    show: false,
    width: 393,
    height: 852,
    useContentSize: true,
    frame: false,
    webPreferences: { offscreen: true }
  })
  const page = window.webContents
  const run = (code) => page.executeJavaScript(code)
  const wait = (ms) => new Promise((done) => setTimeout(done, ms))
  let place
  let cover
  const open = async (name, style = STYLE, saved) => {
    book = join(samples, name)
    await page.loadURL('muni://reader/reader.html')
    await run(`window.places = []
      window.webkit = { messageHandlers: { muni: { postMessage: (m) => places.push(m) } } };0`)
    await run(`${readFileSync(join(web, 'reader.js'), 'utf8')};window.muni = muni;0`)
    const opened = await run(
      `muni.open(${JSON.stringify(name)}, 'muni://reader/book', ${JSON.stringify(style)}, ${JSON.stringify(saved)})`
    )
    place = await now()
    cover = opened.cover
    return opened.toc
  }
  const now = async () => (await run('places.filter((m) => m.place).at(-1)')).place
  const shot = async (name) => {
    if (!pictures) return
    await wait(250)
    writeFileSync(join(pictures, `${name}.png`), (await page.capturePage()).toPNG())
  }
  /** The first words on the screen. */
  const top = () =>
    run(
      `(() => { const r = document.caretRangeFromPoint(40, 80); return r.startContainer.data?.slice(r.startOffset, r.startOffset + 12) })()`
    )

  const cutLines = readFileSync(join(__dirname, 'cut-lines.js'), 'utf8')
  const whole = async () => {
    const result = await run(`(() => {${cutLines}})()`)
    assert.match(result, /^0 of \d{2,} lines/)
    return Number(result.split(' ')[2])
  }

  const toc = await open('강가의 아침.epub')
  let checked = 0
  for (const size of [14, 18, 23, 30])
    for (const serif of [false, true]) {
      await run(`muni.restyle(${JSON.stringify({ size, serif, theme: 'light' })})`)
      checked += await whole()
    }
  await run(`muni.restyle(${JSON.stringify(STYLE)})`)
  assert.equal(toc.length, 6)
  assert.match(cover.picture, /^data:image\/jpeg/)
  assert.equal(await run('document.documentElement.scrollWidth % innerWidth'), 0)
  assert.equal(await run('document.title'), '')
  assert.equal(await run(`document.querySelectorAll('script,body style').length`), 0)
  assert.ok(await run(`document.querySelector('img').naturalWidth === 2`), 'the cover is drawn')
  assert.deepEqual(
    await run(
      `(({ left, width }) => [left, width])(document.querySelector('img.cover').getBoundingClientRect())`
    ),
    [0, await run('innerWidth')],
    'the cover goes from side to side'
  )
  await run('muni.go(0)')
  assert.equal((await now()).page, 1)
  await shot('epub-light')
  await run('muni.go(2)')
  const third = await now()
  assert.match(
    await run(
      `[...document.querySelectorAll('h1')].find((h) => { const b = h.getBoundingClientRect(); return b.left >= 0 && b.left < innerWidth }).textContent`
    ),
    /^3장/
  )

  // Set like a printed book, and the page of each chapter is told.
  const starts = () => run('places.filter((m) => m.starts).at(-1).starts')
  const setting = (selector) =>
    run(
      `(({ textAlign, textIndent }) => [textAlign, textIndent])(getComputedStyle(document.querySelector('${selector}')))`
    )
  assert.deepEqual(await setting('#muni-chapter-2 #p3'), ['start', '18px'])
  assert.equal((await setting('#muni-chapter-2 #p0'))[1], '0px')
  assert.equal((await setting('h1'))[0], 'center')
  assert.equal(await run('document.documentElement.lang'), 'ko')
  const chapters = await starts()
  assert.deepEqual([chapters.length, chapters[0], chapters[2]], [6, 1, third.page])

  // Turned by hand, then larger letters, a serif and back: the same place and the same pages.
  const touch = () => run(`dispatchEvent(new Event('touchstart'));0`)
  await touch()
  await run(`scrollBy({ left: 2 * innerWidth, behavior: 'instant' })`)
  await wait(300)
  const before = await now()
  assert.equal(before.page, third.page + 2)
  const words = await top()
  await run(`muni.restyle({ size: 24, serif: true, theme: 'sepia' })`)
  const larger = await now()
  assert.ok(larger.pages > before.pages)
  assert.ok((await starts())[5] > chapters[5])
  // Every file of the font has come before the pages are counted.
  await wait(500)
  assert.equal(
    await run('Math.round(document.documentElement.scrollWidth / innerWidth)'),
    larger.pages
  )
  assert.equal(larger.letter, before.letter)
  assert.ok(await run(`document.body.innerText.length > 0 && scrollX % innerWidth === 0`))
  await shot('epub-sepia-serif')
  await run(`muni.restyle(${JSON.stringify(STYLE)})`)
  assert.deepEqual(await now(), before)
  assert.equal(await top(), words)

  // Turned on its side while a page is still turning: the page it was turning to.
  const bottom = async (pixels) => {
    await run(`document.documentElement.style.setProperty('--bottom', '${pixels}px');0`)
    await wait(300)
  }
  await run(`muni.turning(${before.page + 1})`)
  await bottom(61)
  assert.equal((await now()).page, before.page + 1)
  await run(`muni.turning(${before.page})`)
  await bottom(60)
  assert.deepEqual(await now(), before)

  // Turned to the side and back.
  window.setContentSize(852, 393)
  await wait(400)
  assert.notEqual((await now()).pages, before.pages)
  // iOS moves the page by itself after that; the reader does so with a touch.
  const aside = await now()
  const back = async () => {
    await run(`scrollBy({ left: -innerWidth, behavior: 'instant' })`)
    await wait(400)
  }
  await back()
  assert.deepEqual(await now(), aside)
  assert.equal(await run('Math.round(scrollX / innerWidth)'), aside.page)
  await touch()
  await back()
  assert.equal((await now()).page, aside.page - 1)
  await run(`muni.turning(${aside.page})`)
  await run(`scrollBy({ left: innerWidth, behavior: 'instant' })`)
  await wait(300)
  // Back to the letter that the last turned page began with.
  const wide = await now()
  await shot('epub-wide')
  window.setContentSize(393, 852)
  await wait(400)
  assert.equal((await now()).letter, wide.letter)
  assert.ok(Math.abs((await now()).page - before.page) <= 1)

  // An iPad: a tenth on each side, and no line longer than 880 pixels.
  for (const [width, height, side] of [
    [1032, 1376, 103],
    [1376, 1032, 248]
  ]) {
    window.setContentSize(width, height)
    await wait(400)
    await run(`muni.restyle(${JSON.stringify({ size: 20, serif: true, theme: 'light' })})`)
    checked += await whole()
    assert.equal(
      await run('Math.round(parseFloat(getComputedStyle(document.body).paddingLeft))'),
      side
    )
    await run('muni.go(0)')
    await shot(`ipad-${width}`)
  }

  window.setContentSize(393, 852)
  await wait(400)

  // Opened again, as it was and with other letters.
  await open('강가의 아침.epub', STYLE, before)
  assert.deepEqual(place, before)
  // The room for the notch comes after that: the pages are counted again, at the same letter.
  await bottom(200)
  const less = await now()
  assert.ok(less.pages > before.pages)
  assert.equal(
    less.pages,
    await run('Math.round(document.documentElement.scrollWidth / innerWidth)')
  )
  assert.equal(less.letter, before.letter)
  await bottom(60)
  assert.deepEqual(await now(), before)
  await open('강가의 아침.epub', { ...STYLE, size: 24 }, before)
  await run(`muni.restyle(${JSON.stringify(STYLE)})`)
  assert.ok(Math.abs((await now()).page - before.page) <= 1)

  // The cover has no letters: it stays when the pages change.
  await open('강가의 아침.epub')
  const cover0 = place
  assert.equal(cover0.page, 0)
  await bottom(200)
  assert.equal((await now()).page, 0)
  await run(`muni.restyle(${JSON.stringify({ ...STYLE, size: 24 })})`)
  assert.equal((await now()).page, 0)
  await bottom(60)
  await run(`muni.restyle(${JSON.stringify(STYLE)})`)
  assert.deepEqual(await now(), cover0)
  await open('강가의 아침.epub', { ...STYLE, size: 24 }, cover0)
  assert.equal(place.page, 0)

  // A link into the next chapter.
  await open('강가의 아침.epub', STYLE, before)
  await run(`document.querySelector('a[href]').click()`)
  assert.ok(
    await run(
      `(() => { const b = document.querySelector('#muni-chapter-2 #p3').getBoundingClientRect(); return b.left >= 0 && b.left < innerWidth })()`
    )
  )

  assert.deepEqual(
    (await open('읽기 좋은 문서.md', { ...STYLE, theme: 'dark' })).map((e) => e.title),
    ['읽기 좋은 문서', '표와 코드', '수식', '긴 표', '긴 글']
  )
  assert.equal((await setting('p'))[0], 'start')
  assert.equal(await run('document.documentElement.lang'), '')
  assert.equal(
    await run(`getComputedStyle(document.querySelector('.contains-task-list')).listStyleType`),
    'none'
  )
  await shot('markdown-dark')
  checked += await whole()
  assert.deepEqual(cover, {})
  for (const size of [14, 30]) {
    await run(`muni.restyle(${JSON.stringify({ size, serif: false, theme: 'dark' })})`)
    checked += await whole()
  }
  await run(`muni.restyle(${JSON.stringify(STYLE)})`)
  assert.equal(await run('muni.isTaken(100, 300)'), false)
  await run(`getSelection().selectAllChildren(document.querySelector('p'))`)
  await wait(50)
  assert.equal(await run('muni.isTaken(100, 300)'), true)
  await run('getSelection().removeAllRanges()')
  await wait(50)
  assert.equal(await run('muni.isTaken(100, 300)'), true)
  await wait(600)
  assert.equal(await run('muni.isTaken(100, 300)'), false)
  assert.ok(await run(`document.querySelectorAll('math').length === 5`))
  assert.ok(
    await run(
      `[...document.querySelectorAll('table,pre')].every((e) => [...e.getClientRects()].every((b) => b.width <= innerWidth))`
    )
  )
  const tooWide = await run(`[...document.querySelectorAll('td,math')].filter((e) =>
    [e, ...(e.tagName === 'math' ? e.children : [])].flatMap((part) => [...part.getClientRects()]).some((b) =>
      Math.floor((b.left + scrollX + 1) / innerWidth) !== Math.floor((b.right + scrollX - 1) / innerWidth)
    )).length`)
  const outside = await run(`[...document.querySelectorAll('p > math')].filter((math) => {
    const room = math.parentElement.getClientRects()
    return [...math.querySelectorAll('mi,mn,mo')].some((sign) => {
      const b = sign.getBoundingClientRect()
      return ![...room].some((r) => b.left >= r.left - 2 && b.right <= r.right + 2)
    })
  }).length`)
  assert.equal(outside, 0, 'a formula is wider than its paragraph')
  assert.equal(tooWide, 0, 'a table or a formula is wider than the page')
  assert.equal(
    await run(`[...document.querySelectorAll('table')].at(-1).style.fontSize`),
    '',
    'a table over two pages keeps its letters'
  )
  await open('짧은 메모.txt')
  assert.ok(place.pages > 1)

  // A book made for this page has its look on top of Muni's; any other has its own, or Muni's.
  const css = (selector, name) =>
    run(`getComputedStyle(document.querySelector('${selector}')).getPropertyValue('${name}')`)
  for (const [mark, plain, color, cell] of [
    ['/* muni-book */', false, 'rgb(1, 2, 3)', '16.74px'],
    ['/* muni-book */', true, 'rgb(1, 2, 3)', '16.74px'],
    ['', false, 'rgb(1, 2, 3)', '36px'],
    ['', true, 'rgb(23, 23, 23)', '25.2px']
  ]) {
    writeFileSync(join(samples, 'look.epub'), await epub(1, 1, `${mark}h1 { color: rgb(1, 2, 3) }`))
    await open('look.epub', { ...STYLE, plain })
    assert.equal(await css('h1', 'color'), color)
    assert.equal(await css('p', 'line-height'), plain && !mark ? '33.3px' : '31.5px')
    if (!mark) assert.equal(await css('h1', 'font-size'), cell)
  }

  // A section of the book that has the name of ours keeps the room above its heading.
  writeFileSync(
    join(samples, 'look.epub'),
    await epub(1, 1, '/* muni-book */h1 { margin: 40px 0 0 }', {
      page: () =>
        '<html xmlns="http://www.w3.org/1999/xhtml"><head><title/><link rel="stylesheet" href="../book.css"/></head><body><section class="chapter"><h1>1장</h1><p>글</p></section></body></html>'
    })
  )
  await open('look.epub')
  assert.equal(await css('h1', 'margin-top'), '40px')

  // The looks of two chapters, each for itself, with the reader's font, sizes and ground.
  const [one, two] = ['#muni-chapter-1', '#muni-chapter-2']
  const serif = { ...STYLE, serif: true }
  await open('서식 있는 책.epub', serif)
  assert.equal(await css(`${one} h1`, 'color'), 'rgb(0, 51, 102)')
  assert.equal(await css(`${two} h1`, 'color'), 'rgb(150, 0, 0)')
  assert.equal(await css(`${one} h1`, 'text-align'), 'start')
  assert.equal(await css(`${two} p`, 'letter-spacing'), 'normal')
  assert.equal(await css(`${one} .mark0`, 'font-weight'), '700')
  assert.equal(await css(`${two} .mark0`, 'font-weight'), '400')
  assert.match(await css(`${one} p`, 'font-family'), /^"?Noto Serif KR/)
  assert.equal(await css(`${one} td`, 'border-bottom-style'), 'solid', 'the sheet in a sheet')
  assert.equal(await css(`${one} td`, 'border-left-style'), 'none')
  for (const [name, value] of [
    ['margin-left', '0px'],
    ['column-count', 'auto'],
    ['background-color', 'rgba(0, 0, 0, 0)']
  ])
    assert.equal(await css(one, name), value)
  assert.equal(await css(`${one} .box`, 'position'), 'static')
  assert.equal(await css(`${one} .box`, 'background-image'), 'none')
  assert.equal(await css(`${one} .wide`, 'overflow-y'), 'visible')
  assert.equal(
    await run(`document.querySelector('#look').textContent.includes('example.com')`),
    false
  )
  assert.equal(await run(`document.querySelectorAll('#book style').length`), 0)
  const text = async () => parseFloat(await css(`${one} .mark0`, 'font-size'))
  assert.ok(Math.abs((await text()) - 18) < 0.3, 'most of the text has the size the reader chose')
  assert.equal(await css(`${one} svg text`, 'font-size'), '9px')
  assert.equal(await css(`${one} svg text`, 'font-family'), 'Arial')
  const sideways = () =>
    run(`[...document.querySelectorAll('.box,table,svg')].filter((e) => [...e.getClientRects()].some((b) =>
      Math.floor((b.left + scrollX + 1) / innerWidth) !== Math.floor((b.right + scrollX - 1) / innerWidth))).length`)
  for (const size of [14, 30, 18]) {
    await run(`muni.restyle(${JSON.stringify({ ...serif, size })})`)
    assert.ok(Math.abs((await text()) - size) < 0.3)
    assert.equal(await css(`${one} svg text`, 'font-size'), '9px')
    assert.equal(await sideways(), 0)
    checked += await whole()
  }
  await run('muni.go(0)')
  await shot('look-light')
  // Dark: what was black on white is light on dark, and a drawing with dark lines has a light ground.
  await run(`muni.restyle(${JSON.stringify({ ...serif, theme: 'dark' })})`)
  const lightness = async (selector, name) =>
    Number(/oklab\(([\d.]+)/.exec(await css(selector, name))?.[1])
  assert.ok((await lightness(`${one} .mark1`, 'color')) > 0.85)
  assert.ok((await lightness(`${one} .box`, 'background-color')) < 0.3)
  assert.ok((await lightness(`${one} h1`, 'color')) > 0.6)
  assert.equal(await css(`${one} svg.drawing`, 'background-color'), 'rgb(255, 255, 255)')
  assert.equal(await css(`${one} .formula`, 'background-color'), 'rgba(0, 0, 0, 0)')
  await shot('look-dark')
  // Muni's look and back, at the same words, though letters are asked for at the same time.
  await run('muni.go(1)')
  const second = await now()
  await run(`Promise.all([
    muni.restyle(${JSON.stringify({ ...serif, plain: true })}),
    muni.restyle(${JSON.stringify({ ...serif, plain: true, size: 24 })})
  ]).then(() => 0)`)
  assert.equal(await css(`${one} td`, 'border-left-style'), 'solid')
  assert.equal(await css(`${one} .mark0`, 'font-size'), '24px')
  // The letters of a drawing are as they were.
  assert.equal(await css(`${one} svg text`, 'font-size'), '9px')
  assert.equal(await css(`${one} svg text`, 'font-family'), 'Arial')
  assert.equal(await css(`${one} .formula`, 'display'), 'inline')
  assert.equal((await now()).page, (await starts())[1])
  await run(`muni.restyle(${JSON.stringify(serif)})`)
  assert.deepEqual(await now(), second)

  await open('셈이 있는 책.epub', serif)
  for (const size of [14, 18, 30]) {
    await run(`muni.restyle(${JSON.stringify({ ...serif, size })})`)
    checked += await whole()
    assert.match(await run(`(() => {${cutLines}})()`), / 0 alone$/)
  }
  await run(`muni.restyle(${JSON.stringify(serif)})`)
  await shot('calculations')

  console.log(`${checked} lines, none cut`)

  const start = Date.now()
  await open('long.epub')
  console.log(`long book: ${place.pages} pages in ${Date.now() - start} ms`)
  const again = Date.now()
  await run(`muni.restyle({ size: 20, serif: false, theme: 'light' })`)
  console.log(`other letters: ${Date.now() - again} ms`)
  console.log('the page of the iOS app works')
}

app
  .whenReady()
  .then(main)
  .then(
    () => app.exit(0),
    (error) => {
      console.error(error)
      app.exit(1)
    }
  )
