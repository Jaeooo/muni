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

async function epub(chapters, paragraphs, css = '') {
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
