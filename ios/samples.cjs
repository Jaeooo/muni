// Small books for the checks of the iOS app. `node ios/samples.cjs <folder>` writes them.
const { mkdirSync, writeFileSync } = require('node:fs')
const { join } = require('node:path')
const JSZip = require('jszip')
const { pdf } = require('../tests/app/fixtures.cjs')

const PNG =
  'iVBORw0KGgoAAAANSUhEUgAAAAIAAAADCAIAAAA2iEnWAAAAEElEQVR4nGP4z8AARAwQCgAf7gP9i18U1AAAAABJRU5ErkJggg=='
const SENTENCES = [
  '아침 안개가 걷히자 강 건너 마을이 천천히 모습을 드러냈다.',
  '그는 오래된 책을 펼쳐 어제 읽던 곳을 찾았다.',
  '종이 넘기는 소리만 조용한 방 안에 남았다.',
  '창밖에서는 바람이 나뭇잎을 가볍게 흔들고 지나갔다.',
  '몇 줄을 읽다가 문득 고개를 들어 먼 산을 바라보았다.'
]
const paragraph = (n) =>
  Array.from({ length: 5 }, (_, i) => SENTENCES[(n * 3 + i) % SENTENCES.length]).join(' ')

async function epub(chapters, paragraphs, css = '', more = {}) {
  const zip = new JSZip()
  const names = Array.from({ length: chapters }, (_, i) => `text/c${i + 1}.xhtml`)
  const xhtml = (body) =>
    `<?xml version="1.0"?><html xmlns="http://www.w3.org/1999/xhtml"><head><title>x</title><link rel="stylesheet" href="../book.css"/></head><body>${body}</body></html>`
  zip.file('mimetype', 'application/epub+zip')
  zip.file(
    'META-INF/container.xml',
    '<container><rootfiles><rootfile full-path="OEBPS/book.opf"/></rootfiles></container>'
  )
  zip.file('OEBPS/book.css', css)
  // `files` go beside it, and `page` makes a chapter of its own.
  for (const [name, text] of Object.entries(more.files ?? {})) zip.file(`OEBPS/${name}`, text)
  zip.file('OEBPS/images/cover.png', Buffer.from(PNG, 'base64'))
  zip.file(
    'OEBPS/text/cover.xhtml',
    xhtml(
      '<svg viewBox="0 0 2 3" xmlns:xlink="http://www.w3.org/1999/xlink"><image width="2" height="3" xlink:href="../images/cover.png"/></svg>'
    )
  )
  names.forEach((name, i) =>
    zip.file(
      `OEBPS/${name}`,
      more.page?.(i) ??
        xhtml(
          `<h1>${i + 1}장. 강가의 아침</h1>` +
            Array.from(
              { length: paragraphs },
              (_, n) => `<p id="p${n}">${paragraph(i + n)}</p>`
            ).join('') +
            (i
              ? ''
              : '<p><a href="c2.xhtml#p3">다음 장으로</a><script>document.title = "ran"</script></p>')
        )
    )
  )
  zip.file(
    'OEBPS/nav.xhtml',
    xhtml(
      `<nav epub:type="toc"><ol>${names.map((name, i) => `<li><a href="${name}">${i + 1}장. 강가의 아침</a></li>`).join('')}</ol></nav>`
    )
  )
  const files = ['text/cover.xhtml', ...names]
  zip.file(
    'OEBPS/book.opf',
    `<package><metadata><dc:language>ko</dc:language></metadata><manifest><item id="nav" href="nav.xhtml" properties="nav"/>${files.map((name, i) => `<item id="c${i}" href="${name}"/>`).join('')}</manifest><spine>${files.map((_, i) => `<itemref idref="c${i}"/>`).join('')}</spine></package>`
  )
  return zip.generateAsync({ type: 'nodebuffer', compression: 'DEFLATE' })
}

/** An e-book like those that are sold: each chapter with a look of its own, in fixed sizes. */
const styled = () =>
  epub(2, 0, '', {
    files: {
      'one.css': `@import url("base.css"); @import "https://example.com/far.css";
        @font-face { font-family: Own; src: url(own.woff) }
        html, body { margin: 40px; height: 100vh; columns: 2; background: #fff; color: #000 }
        body { font-size: 10pt; line-height: 22px }
        body.novel > h1 { color: #003366; font: bold 20px Own, serif }
        .chapter { letter-spacing: 1px }
        p { margin: 0; text-indent: 2em; font-family: Own }
        .box { background: #eeeeee; color: black; padding: 8px; width: 900px; position: fixed;
          background-image: url(https://example.com/a.png) }
        .wide { overflow: hidden; height: 30px }
        svg text { font-size: 9px; font-family: Arial }`,
      'base.css':
        'td { border-bottom: 1px solid #cccccc; padding: 4px 8px 4px 0 } p::first-letter { font-weight: 700 }',
      'two.css':
        'h1 { color: rgb(150, 0, 0); text-align: right } p { text-indent: 0; font-size: small }'
    },
    page: (i) =>
      `<?xml version="1.0"?><html xmlns="http://www.w3.org/1999/xhtml"><head><title/><link href="../${i ? 'two' : 'one'}.css" type="text/css" rel="stylesheet"/><style>/*<![CDATA[*/ .mark${i} { font-weight: 700 } /*]]>*/</style></head><body class="novel">` +
      `<h1>${i + 1}장. 꾸민 글</h1><p class="mark0">${paragraph(i)}</p><p class="mark1" style="color:#000;font-size:10pt">${paragraph(i + 1)}</p>` +
      `<div class="box">${SENTENCES[0]}</div><div class="wide">${paragraph(2)}</div>` +
      `<table><tr><td>1주차</td><td>${SENTENCES[1]}</td></tr><tr><td>인과관계</td><td>${paragraph(3)}</td></tr></table>` +
      '<svg width="200" height="60" viewBox="0 0 200 60"><rect x="1" y="1" width="80" height="30" fill="none" stroke="#242424"/><text x="8" y="20">빨간색 광고</text></svg>' +
      `<p>넓이는 <svg class="formula" width="1em" height="1em" viewBox="0 0 10 10"><path d="M0 0L10 10" stroke="currentColor"/></svg>이다.</p>` +
      Array.from({ length: 12 }, (_, n) => `<p>${paragraph(n)}</p>`).join('') +
      '</body></html>'
  })

/** Calculations in a grid and headings inside a paragraph, some of which come at the end of a page. */
const calculations = () =>
  epub(
    2,
    0,
    `/* muni-book */
p { margin: 0 }
.calc { display: grid; grid-template-columns: fit-content(40%) minmax(0, 1fr); align-items: baseline; gap: .9em 1em; margin: 1em 0 }
.calc dt, .calc dd { break-inside: avoid }
.calc dd { display: grid; gap: .25em; margin: 0 }
.step b:first-child { display: block; break-after: avoid }`,
    {
      page: (i) =>
        '<?xml version="1.0"?><html xmlns="http://www.w3.org/1999/xhtml"><head><title/><link href="../book.css" rel="stylesheet"/></head><body>' +
        `<h1>${i + 1}장. 셈</h1>` +
        Array.from({ length: 40 }, (_, n) => {
          const row = (name) =>
            `<dt>${name}</dt><dd><span>= 480 × ${n + 2}</span><span>= ${480 * (n + 2)}</span></dd>`
          return (
            (n % 5 ? '' : `<h2>${n / 5 + 1}절</h2>`) +
            `<p>${SENTENCES.slice(0, 1 + (n % 4)).join(' ')}</p><dl class="calc">${row('종이')}${row('나뭇잎')}${n % 3 ? row('강') : ''}</dl><p class="step"><b>답</b>${SENTENCES[n % 5]} ${SENTENCES[(n + 1) % 5]}</p>`
          )
        }).join('') +
        // Longer than a page.
        `<dl class="calc">${Array.from({ length: 20 }, (_, n) => `<dt>${n + 1}일</dt><dd><span>= ${n} + 1</span><span>= ${n + 1}</span></dd>`).join('')}</dl></body></html>`
    }
  )

const markdown = `# 읽기 좋은 문서

${paragraph(1)}

- [x] 1장 읽기
- [ ] 2장 읽기

## 표와 코드

| 이름 | 하는 일 | 값 |
| --- | --- | ---: |
| 글자 크기 | 본문의 크기를 바꾼다 | 18 |
| 명조 | 책과 비슷한 글꼴을 쓴다 | 켬 |

| 주소 | 뜻 |
| --- | --- |
| ${'example'.repeat(12)} | 아주 긴 낱말 |

\`\`\`js
const page = Math.round(scrollX / innerWidth) // 지금 보고 있는 쪽을 셈한다
\`\`\`

## 수식

넓이는 $S = \\pi r^2$이고 합은 다음과 같다.

$
\\sum_{k=1}^{n} k = \\frac{n(n+1)}{2}
$

| 양 | 식 | 다른 꼴 |
| --- | --- | --- |
| 합 | $\\sum_{k=1}^{n} k = \\frac{n(n+1)}{2}$ | $1 + 2 + 3 + \\cdots + (n-1) + n$ |

$$
(a+b+c)^2 = a^2 + b^2 + c^2 + 2ab + 2bc + 2ca = a(a+2b) + b(b+2c) + c(c+2a)
$$

## 긴 표

| 번호 | 문장 |
| --- | --- |
${Array.from({ length: 40 }, (_, n) => `| ${n + 1} | ${SENTENCES[n % 5]} |`).join('\n')}

## 긴 글

${Array.from({ length: 24 }, (_, n) => paragraph(n)).join('\n\n')}
`

async function write(folder) {
  mkdirSync(folder, { recursive: true })
  const put = (name, data) => writeFileSync(join(folder, name), data)
  put('강가의 아침.epub', await epub(6, 14))
  put('읽기 좋은 문서.md', markdown)
  put(
    '짧은 메모.txt',
    Array.from({ length: 60 }, (_, n) => `${n + 1}. ${SENTENCES[n % 5]}`).join('\n')
  )
  put('서식 있는 책.epub', await styled())
  put('셈이 있는 책.epub', await calculations())
  put('알파.pdf', pdf(5))
  put('긴 책.epub', await epub(40, 120))
  put('깨진 책.epub', 'not a book')
  put('깨진 문서.pdf', 'not a document')
  put(
    '꾸민 책.epub',
    await epub(
      2,
      4,
      `/* muni-book */
h1 { padding: .4em .6em; border-radius: 8px; background: #12395a; color: #fff; }
p { padding: .6em .8em; border: 1.5px solid #12395a; border-radius: 8px; -webkit-box-decoration-break: clone; box-decoration-break: clone; }`
    )
  )
}

module.exports = { epub, write }
if (require.main === module) write(process.argv[2])
