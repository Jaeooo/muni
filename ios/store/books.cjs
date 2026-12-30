/* eslint-disable @typescript-eslint/no-require-imports */
// The books in the pictures of the App Store, in Korean and English: `npx electron ios/store/books.cjs`
// writes them to ios/store/books. The novels are out of copyright: the English text is the original,
// the Korean one was translated for these pictures. The rest was written for them.
const { app, BrowserWindow } = require('electron')
const { mkdirSync, rmSync, writeFileSync } = require('node:fs')
const { join } = require('node:path')
const JSZip = require('jszip')

if (process.env.UD) app.setPath('userData', process.env.UD)
app.commandLine.appendSwitch('force-device-scale-factor', '1')

const ALICE = {
  en: {
    chapters: [
      'Down the Rabbit-Hole',
      'The Pool of Tears',
      'A Caucus-Race and a Long Tale',
      'The Rabbit Sends in a Little Bill',
      'Advice from a Caterpillar',
      'Pig and Pepper',
      'A Mad Tea-Party',
      'The Queen’s Croquet-Ground',
      'The Mock Turtle’s Story',
      'The Lobster Quadrille',
      'Who Stole the Tarts?',
      'Alice’s Evidence'
    ],
    text: [
      'Alice was beginning to get very tired of sitting by her sister on the bank, and of having nothing to do: once or twice she had peeped into the book her sister was reading, but it had no pictures or conversations in it, “and what is the use of a book,” thought Alice “without pictures or conversations?”',
      'So she was considering in her own mind (as well as she could, for the hot day made her feel very sleepy and stupid), whether the pleasure of making a daisy-chain would be worth the trouble of getting up and picking the daisies, when suddenly a White Rabbit with pink eyes ran close by her.',
      'There was nothing so <i>very</i> remarkable in that; nor did Alice think it so <i>very</i> much out of the way to hear the Rabbit say to itself, “Oh dear! Oh dear! I shall be late!” (when she thought it over afterwards, it occurred to her that she ought to have wondered at this, but at the time it all seemed quite natural); but when the Rabbit actually <i>took a watch out of its waistcoat-pocket</i>, and looked at it, and then hurried on, Alice started to her feet, for it flashed across her mind that she had never before seen a rabbit with either a waistcoat-pocket, or a watch to take out of it, and burning with curiosity, she ran across the field after it, and fortunately was just in time to see it pop down a large rabbit-hole under the hedge.',
      'In another moment down went Alice after it, never once considering how in the world she was to get out again.',
      'The rabbit-hole went straight on like a tunnel for some way, and then dipped suddenly down, so suddenly that Alice had not a moment to think about stopping herself before she found herself falling down a very deep well.',
      'Either the well was very deep, or she fell very slowly, for she had plenty of time as she went down to look about her and to wonder what was going to happen next.'
    ]
  },
  ko: {
    chapters: [
      '토끼 굴 속으로',
      '눈물 웅덩이',
      '코커스 경주와 긴 이야기',
      '토끼가 빌을 들여보내다',
      '애벌레의 충고',
      '돼지와 후추',
      '이상한 다과회',
      '여왕의 크로케 경기장',
      '가짜 거북의 이야기',
      '바닷가재의 춤',
      '누가 타르트를 훔쳤을까?',
      '앨리스의 증언'
    ],
    text: [
      '앨리스는 언니와 나란히 강둑에 앉아 아무 할 일도 없이 있는 것이 몹시 지루해지기 시작했다. 언니가 읽는 책을 한두 번 들여다보았지만 그림도 대화도 없었다. ‘그림도 대화도 없는 책이 무슨 소용이람?’ 앨리스는 생각했다.',
      '날이 더워서 졸리고 머리가 멍했지만, 앨리스는 데이지 꽃목걸이를 만드는 즐거움이 일어나서 꽃을 꺾는 수고만큼 값이 있을지 곰곰이 따져 보고 있었다. 그때 갑자기 눈이 분홍빛인 하얀 토끼 한 마리가 바로 곁을 달려 지나갔다.',
      '그것은 그리 놀라운 일이 아니었다. 토끼가 “이런! 이런! 늦겠는걸!” 하고 혼잣말하는 소리를 듣고도 앨리스는 그다지 이상하다고 생각하지 않았다. 나중에 돌이켜 보니 놀라야 마땅했지만, 그때는 모든 것이 아주 자연스러워 보였다. 그러나 토끼가 조끼 주머니에서 시계를 꺼내 보고는 서둘러 가자 앨리스는 벌떡 일어섰다. 조끼 주머니가 있는 토끼도, 거기서 꺼낼 시계가 있는 토끼도 여태 본 적이 없다는 생각이 번뜩 스쳤기 때문이다.',
      '호기심에 불타는 마음으로 앨리스는 토끼를 쫓아 들판을 가로질러 달렸고, 토끼가 산울타리 아래 커다란 굴로 쏙 들어가는 것을 때맞추어 보았다. 다음 순간 앨리스도 토끼를 따라 뛰어들었다. 도대체 어떻게 다시 나올지는 한 번도 생각하지 않았다.',
      '토끼 굴은 한동안 굴길처럼 곧게 이어지다가 갑자기 아래로 푹 꺼졌다. 너무나 갑작스러워서 앨리스는 멈출 생각을 할 틈도 없이 아주 깊은 우물 속으로 떨어지고 있었다.',
      '우물이 몹시 깊었거나 앨리스가 아주 천천히 떨어졌거나 둘 중 하나였다. 떨어지는 동안 주위를 둘러보고 다음에는 무슨 일이 일어날지 궁금해할 시간이 넉넉했으니까.'
    ]
  }
}

/** Ground, ink and a drawing of 300 x 420 for each cover. */
const COVERS = {
  alice: [
    '#26324a',
    '#f1ece0',
    [130, 104, 78, 52, 26]
      .map((r, i) => `<ellipse cx="150" cy="${292 + i * 7}" rx="${r}" ry="${r * 0.62}"/>`)
      .join('')
  ],
  pride: [
    '#d9cfbd',
    '#2b2a28',
    '<circle cx="118" cy="290" r="66"/><circle cx="182" cy="290" r="66"/>'
  ],
  holmes: ['#2b2b2b', '#e9e4d8', '<circle cx="136" cy="270" r="62"/><path d="M181 315L236 370"/>'],
  whale: [
    '#a9bac9',
    '#1e2b3a',
    [250, 285, 320, 355].map((y) => `<path d="M30 ${y}q30-24 60 0t60 0t60 0t60 0"/>`).join('')
  ],
  monster: ['#5b6553', '#f0ebdf', '<path d="M176 212L112 304H168L126 392"/>'],
  time: [
    '#e9e4d9',
    '#33302b',
    '<circle cx="150" cy="292" r="84"/><path d="M150 292V236M150 292L190 314"/>'
  ],
  odyssey: [
    '#3a4a52',
    '#efe9dc',
    '<path d="M150 208V338M150 214L218 326H150M62 346H238Q220 384 184 384H116Q80 384 62 346Z"/>'
  ]
}

const NOVELS = {
  en: [
    [
      'The Odyssey',
      'Homer',
      'odyssey',
      'Tell me, O Muse, of that ingenious hero who travelled far and wide.'
    ],
    [
      'The Time Machine',
      'H. G. Wells',
      'time',
      'The Time Traveller was expounding a recondite matter to us.'
    ],
    [
      'Frankenstein',
      'Mary Shelley',
      'monster',
      'You will rejoice to hear that no disaster has accompanied the commencement of an enterprise.'
    ],
    ['Moby-Dick', 'Herman Melville', 'whale', 'Call me Ishmael.'],
    [
      'Sherlock Holmes',
      'Arthur Conan Doyle',
      'holmes',
      'To Sherlock Holmes she is always the woman.'
    ],
    ['Pride and Prejudice', 'Jane Austen', 'pride', 'It is a truth universally acknowledged.'],
    ['Alice in Wonderland', 'Lewis Carroll', 'alice']
  ],
  ko: [
    [
      '오디세이아',
      '호메로스',
      'odyssey',
      '들려주소서, 뮤즈여, 멀리 떠돌았던 지혜로운 사람의 이야기를.'
    ],
    [
      '타임머신',
      '허버트 조지 웰스',
      'time',
      '시간 여행자는 우리에게 어려운 이야기를 풀어 놓고 있었다.'
    ],
    [
      '프랑켄슈타인',
      '메리 셸리',
      'monster',
      '모험의 시작에 아무런 재앙도 따르지 않았다는 소식을 들으면 기뻐하시겠지요.'
    ],
    ['모비 딕', '허먼 멜빌', 'whale', '나를 이슈메일이라 불러 다오.'],
    ['셜록 홈스', '아서 코넌 도일', 'holmes', '셜록 홈스에게 그는 언제나 ‘그 여인’이다.'],
    ['오만과 편견', '제인 오스틴', 'pride', '누구나 인정하는 진리가 있다.'],
    ['이상한 나라의 앨리스', '루이스 캐럴', 'alice']
  ]
}

const NOTES = {
  en: {
    'Calculus Notes.md': `# Calculus Notes

A derivative tells how fast a value changes at one point.

$$
f'(x) = \\lim_{h \\to 0} \\frac{f(x+h) - f(x)}{h}
$$

## Derivatives to remember

| Function | Derivative |
| --- | --- |
| $x^n$ | $n x^{n-1}$ |
| $\\sin x$ | $\\cos x$ |
| $e^x$ | $e^x$ |
| $\\ln x$ | $\\frac{1}{x}$ |

## The fundamental theorem

$$
\\int_a^b f(x)\\,dx = F(b) - F(a)
$$

- [x] Read chapter 3
- [ ] Practice the chain rule
`,
    'Trip to Lisbon.md': `# Trip to Lisbon

| Day | Plan |
| --- | --- |
| 1 | Alfama and the castle |
| 2 | Belém by tram |
| 3 | Day trip to Sintra |

Bring comfortable shoes: the city is all hills.
`,
    'Reading List.txt':
      'Reading List\n\nAlice in Wonderland\nPride and Prejudice\nMoby-Dick\nThe Time Machine\nThe Odyssey\n'
  },
  ko: {
    '미적분 노트.md': `# 미적분 노트

미분은 한 점에서 값이 얼마나 빠르게 변하는지 알려 준다.

$$
f'(x) = \\lim_{h \\to 0} \\frac{f(x+h) - f(x)}{h}
$$

## 외워 둘 도함수

| 함수 | 도함수 |
| --- | --- |
| $x^n$ | $n x^{n-1}$ |
| $\\sin x$ | $\\cos x$ |
| $e^x$ | $e^x$ |
| $\\ln x$ | $\\frac{1}{x}$ |

## 미적분학의 기본 정리

$$
\\int_a^b f(x)\\,dx = F(b) - F(a)
$$

- [x] 3장 읽기
- [ ] 연쇄 법칙 연습하기
`,
    '리스본 여행.md': `# 리스본 여행

| 날 | 할 일 |
| --- | --- |
| 1 | 알파마와 성 |
| 2 | 전차로 벨렝 |
| 3 | 신트라 당일치기 |

언덕이 많으니 편한 신발을 챙긴다.
`,
    '읽을 책.txt': '읽을 책\n\n이상한 나라의 앨리스\n오만과 편견\n모비 딕\n타임머신\n오디세이아\n'
  }
}

const wave = (y, rise, length, ink) =>
  `<path fill="none" stroke="${ink}" stroke-width="2.4" d="M0 ${y}${Array.from({ length: 121 }, (_, i) => `L${i * 3} ${(y - rise * Math.sin((i * 3 * 2 * Math.PI) / length)).toFixed(1)}`).join('')}"/>`
const drawing = (inside) => `<svg viewBox="0 0 360 150">${inside}</svg>`
const axis = '<path d="M0 75H360" stroke="#bbb"/>'
const bell = `<path d="M10 135H350" stroke="#bbb"/><path fill="none" stroke="#222" stroke-width="2.4" d="M10 134${Array.from({ length: 69 }, (_, i) => `L${10 + i * 5} ${(134 - 118 * Math.exp(-(((i - 34) / 11) ** 2) / 2)).toFixed(1)}`).join('')}"/>`
const bent = `<rect y="75" width="360" height="75" fill="#eef1f4"/><path d="M180 5V145" stroke="#bbb" stroke-dasharray="4 4"/><path fill="none" stroke="#222" stroke-width="2.4" d="M80 5L180 75L226 145"/>`

const PAPERS = {
  en: {
    'Waves and Light.pdf': [
      [
        'Waves',
        'A wave carries energy from one place to another. The material it passes through only moves back and forth.',
        drawing(axis + wave(75, 48, 180, '#222')),
        'y = A sin(kx − ωt)',
        'A is the height of the wave, k tells how close its crests are, and ω how fast it goes up and down.'
      ],
      [
        'Speed',
        'The speed of a wave is its wavelength times its frequency. A shorter wave of the same speed goes up and down more often.',
        drawing(axis + wave(75, 44, 180, '#222') + wave(75, 44, 90, '#9aa7b4')),
        'v = λf',
        'In empty space every colour of light has the same speed, about 3.00 × 10⁸ m/s.'
      ],
      [
        'Refraction',
        'Light turns where it enters water or glass, because it is slower there than in air.',
        drawing(bent),
        'n₁ sin θ₁ = n₂ sin θ₂',
        'The larger n is, the slower the light. For water n is about 1.33.'
      ],
      [
        'Interference',
        'Two waves in the same place add up. Crest on crest makes a higher wave, crest on trough cancels.',
        drawing(axis + wave(75, 24, 120, '#9aa7b4') + wave(75, 52, 120, '#222')),
        'd sin θ = mλ',
        'Light through two slits is bright in the directions where m is a whole number.'
      ],
      [
        'Summary',
        'Four ideas describe most of what waves do.',
        '',
        'v = λf',
        'Waves carry energy. Speed is wavelength times frequency. Light turns where its speed changes. Waves in the same place add up.'
      ]
    ],
    'Statistics Basics.pdf': [
      [
        'Statistics Basics',
        'The mean is the centre of the data. The standard deviation tells how far the values spread around it.',
        drawing(bell),
        'z = (x − μ) / σ',
        'In a normal distribution about 68% of the values are within one standard deviation of the mean.'
      ],
      [
        'Samples',
        'A larger sample gives a steadier mean.',
        '',
        'σ / √n',
        'To halve the error of the mean, take four times as many values.'
      ]
    ]
  },
  ko: {
    '파동과 빛.pdf': [
      [
        '파동',
        '파동은 에너지를 한 곳에서 다른 곳으로 옮긴다. 파동이 지나가는 물질은 제자리에서 오갈 뿐이다.',
        drawing(axis + wave(75, 48, 180, '#222')),
        'y = A sin(kx − ωt)',
        'A는 파동의 높이다. k는 마루가 얼마나 촘촘한지, ω는 얼마나 빠르게 오르내리는지 나타낸다.'
      ],
      [
        '속력',
        '파동의 속력은 파장과 진동수를 곱한 값이다. 속력이 같으면 파장이 짧을수록 더 자주 오르내린다.',
        drawing(axis + wave(75, 44, 180, '#222') + wave(75, 44, 90, '#9aa7b4')),
        'v = λf',
        '진공에서는 모든 색의 빛이 같은 속력으로 간다. 약 3.00 × 10⁸ m/s다.'
      ],
      [
        '굴절',
        '빛은 물이나 유리로 들어갈 때 꺾인다. 그 안에서는 공기에서보다 느리기 때문이다.',
        drawing(bent),
        'n₁ sin θ₁ = n₂ sin θ₂',
        'n이 클수록 빛이 느리다. 물의 n은 약 1.33이다.'
      ],
      [
        '간섭',
        '두 파동이 한곳에서 만나면 더해진다. 마루끼리 만나면 높아지고, 마루와 골이 만나면 사라진다.',
        drawing(axis + wave(75, 24, 120, '#9aa7b4') + wave(75, 52, 120, '#222')),
        'd sin θ = mλ',
        '두 틈을 지난 빛은 m이 정수인 방향에서 밝다.'
      ],
      [
        '정리',
        '파동이 하는 일은 대부분 네 가지로 설명된다.',
        '',
        'v = λf',
        '파동은 에너지를 옮긴다. 속력은 파장 곱하기 진동수다. 빛은 속력이 바뀌는 곳에서 꺾인다. 한곳에서 만난 파동은 더해진다.'
      ]
    ],
    '통계 기초.pdf': [
      [
        '통계 기초',
        '평균은 자료의 중심이다. 표준편차는 값이 평균에서 얼마나 퍼져 있는지 알려 준다.',
        drawing(bell),
        'z = (x − μ) / σ',
        '정규분포에서는 값의 약 68%가 평균에서 표준편차 하나 안에 있다.'
      ],
      [
        '표본',
        '표본이 클수록 평균이 덜 흔들린다.',
        '',
        'σ / √n',
        '평균의 오차를 반으로 줄이려면 값을 네 배로 모아야 한다.'
      ]
    ]
  }
}

const FONTS = `font-family: Pretendard, sans-serif`
const page = (inside, css) =>
  `data:text/html;charset=utf-8,${encodeURIComponent(`<!doctype html><meta charset="utf-8"><style>*{box-sizing:border-box;margin:0}${css}</style>${inside}`)}`

const coverPage = (title, author, [ground, ink, inside]) =>
  page(
    `<main><h1>${title}</h1><p>${author}</p><svg viewBox="0 0 300 420" fill="none" stroke="${ink}" stroke-width="3" stroke-linejoin="round" stroke-linecap="round">${inside}</svg></main>`,
    `main{position:relative;width:600px;height:840px;background:${ground};color:${ink};padding:64px 56px;${FONTS}}
     h1{font:700 60px/1.2 'Noto Serif KR',Pretendard,serif;word-break:keep-all;letter-spacing:-.02em}
     p{margin-top:20px;font-size:28px;opacity:.75}svg{position:absolute;inset:0;width:600px;height:840px}`
  )

const paperPage = (sections) =>
  page(
    sections
      .map(
        ([title, first, picture, formula, second]) =>
          `<section><h1>${title}</h1><p>${first}</p>${picture}<div>${formula}</div><p>${second}</p></section>`
      )
      .join(''),
    `@page{size:148mm 210mm;margin:0}section{width:148mm;height:210mm;padding:17mm 15mm;break-after:page;${FONTS};color:#1c1c1c}
     section:last-child{break-after:auto}h1{font-size:25pt;margin-bottom:7mm}p{font-size:13.5pt;line-height:1.7;word-break:keep-all}
     svg{display:block;width:100%;margin:8mm 0}div{margin:7mm 0;padding:5mm;border-radius:3mm;background:#f3f3f5;text-align:center;font:italic 17pt 'Times New Roman',serif}`
  )

async function epub(chapters, cover, language) {
  const zip = new JSZip()
  const xhtml = (body) =>
    `<?xml version="1.0"?><html xmlns="http://www.w3.org/1999/xhtml"><head><title>x</title></head><body>${body}</body></html>`
  zip.file('mimetype', 'application/epub+zip')
  zip.file(
    'META-INF/container.xml',
    '<container><rootfiles><rootfile full-path="OEBPS/book.opf"/></rootfiles></container>'
  )
  zip.file('OEBPS/cover.png', cover)
  zip.file('OEBPS/cover.xhtml', xhtml('<img src="cover.png" alt=""/>'))
  chapters.forEach(([title, paragraphs], i) =>
    zip.file(
      `OEBPS/c${i}.xhtml`,
      xhtml(`<h1>${title}</h1>${paragraphs.map((text) => `<p>${text}</p>`).join('')}`)
    )
  )
  zip.file(
    'OEBPS/nav.xhtml',
    xhtml(
      `<nav epub:type="toc"><ol>${chapters.map(([title], i) => `<li><a href="c${i}.xhtml">${title}</a></li>`).join('')}</ol></nav>`
    )
  )
  const files = ['cover', ...chapters.map((_, i) => `c${i}`)]
  zip.file(
    'OEBPS/book.opf',
    `<package><metadata><dc:language>${language}</dc:language></metadata><manifest><item id="nav" href="nav.xhtml" properties="nav"/>${files.map((name) => `<item id="${name}" href="${name}.xhtml"/>`).join('')}</manifest><spine>${files.map((name) => `<itemref idref="${name}"/>`).join('')}</spine></package>`
  )
  return zip.generateAsync({ type: 'nodebuffer', compression: 'DEFLATE' })
}

app
  .whenReady()
  .then(async () => {
    const window = new BrowserWindow({
      show: false,
      frame: false,
      webPreferences: { offscreen: true }
    })
    window.setContentSize(600, 840)
    for (const language of ['ko', 'en']) {
      const folder = join(__dirname, 'books', language)
      rmSync(folder, { recursive: true, force: true })
      mkdirSync(folder, { recursive: true })
      const put = (name, data) => writeFileSync(join(folder, name), data)
      for (const [title, author, cover, first] of NOVELS[language]) {
        await window.loadURL(coverPage(title, author, COVERS[cover]))
        await window.webContents.executeJavaScript('document.fonts.ready.then(() => 0)')
        await new Promise((resolve) => setTimeout(resolve, 300))
        const picture = (await window.capturePage()).toPNG()
        const { chapters, text } = ALICE[language]
        put(
          `${title}.epub`,
          await epub(
            first ? [[title, [first]]] : chapters.map((name, i) => [name, i ? [] : text]),
            picture,
            language
          )
        )
      }
      for (const [name, text] of Object.entries(NOTES[language])) put(name, text)
      for (const [name, sections] of Object.entries(PAPERS[language])) {
        await window.loadURL(paperPage(sections))
        put(
          name,
          await window.webContents.printToPDF({ preferCSSPageSize: true, printBackground: true })
        )
      }
    }
    app.exit()
  })
  .catch((error) => {
    console.error(error)
    app.exit(1)
  })
