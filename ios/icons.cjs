/* eslint-disable @typescript-eslint/no-require-imports */
// Draws the app icons that can be chosen: `npx electron ios/icons.cjs`.
// The fourth, AppIcon-Pattern, is the icon of the desktop app and is only copied to a small picture.
const { app, BrowserWindow, nativeImage } = require('electron')
const { mkdirSync, writeFileSync } = require('node:fs')
const { join } = require('node:path')
const { crc32, deflateSync } = require('node:zlib')

if (process.env.UD) app.setPath('userData', process.env.UD)
app.commandLine.appendSwitch('force-device-scale-factor', '1')
const assets = join(__dirname, 'Muni/Assets.xcassets')

// The three sheets from the back to the front. The folder has the dark of the app, #121212.
const ICONS = {
  AppIcon: [
    ['#8a8a8a', '#666666'],
    ['#cfcfcf', '#a8a8a8'],
    ['#ffffff', '#e4e4e4']
  ],
  'AppIcon-Sunset': [
    ['#ffffff', '#ececec'],
    ['#ffd79a', '#ffb066'],
    ['#ff9a5c', '#f0466f']
  ],
  'AppIcon-Ocean': [
    ['#ffffff', '#ececec'],
    ['#a5ecec', '#5cc8ee'],
    ['#4fb4ff', '#4450ea']
  ]
}
const PLACES = [
  'left:246px;top:226px;width:550px;rotate:6deg',
  'left:222px;top:276px;width:570px;rotate:-4deg',
  'left:202px;top:372px;width:620px'
]

const page = (sheets) => `<!doctype html><meta charset="utf-8"><style>
  body { margin: 0; height: 1024px; overflow: hidden; background: linear-gradient(#fff, #ebebeb) }
  body > * { position: absolute }
  svg { left: 0; top: 0; filter: drop-shadow(0 26px 30px #0000004d) }
  .sheet { height: 470px; border-radius: 40px; box-shadow: 0 -2px 22px #00000073, inset 0 3px 2px #ffffff8c, inset 2px 0 2px #ffffff33 }
  .front { left: 112px; top: 510px; width: 800px; height: 380px; border-radius: 46px 46px 88px 88px;
    background: linear-gradient(#3a3a3a4d, #1c1c1c8c 45%, #121212f2); backdrop-filter: blur(26px) saturate(1.5);
    box-shadow: inset 0 4px 2px #ffffffb3, inset 3px 0 3px #ffffff33, inset -3px 0 3px #ffffff26, inset 0 -4px 8px #ffffff1f, 0 -8px 26px #00000059 }
  .shine { left: 112px; top: 510px; width: 800px; height: 150px; border-radius: 46px 46px 0 0; background: linear-gradient(#ffffff38, #ffffff00) }
</style>
<svg width="1024" height="1024">
  <linearGradient id="folder" x2="0" y2="1"><stop stop-color="#4a4a4a"/><stop offset=".5" stop-color="#1c1c1c"/><stop offset="1" stop-color="#121212"/></linearGradient>
  <linearGradient id="edge" gradientUnits="userSpaceOnUse" x2="0" y1="166" y2="470"><stop stop-color="#fff" stop-opacity=".4"/><stop offset="1" stop-color="#fff" stop-opacity="0"/></linearGradient>
  <path fill="url(#folder)" d="M112 238a72 72 0 0 1 72-72h196c25 0 48 10 64 29l34 38c12 13 28 20 46 20h316a72 72 0 0 1 72 72v477a88 88 0 0 1-88 88H200a88 88 0 0 1-88-88z"/>
  <path fill="none" stroke="url(#edge)" stroke-width="4" d="M115 470V238a69 69 0 0 1 69-69h196c24 0 46 10 62 28l34 38c12 14 30 21 48 21h316a69 69 0 0 1 69 69v148"/>
</svg>
${sheets.map(([from, to], at) => `<div class="sheet" style="${PLACES[at]};background:linear-gradient(160deg,${from},${to})"></div>`).join('')}
<div class="front"></div><div class="shine"></div>`

/** A PNG without transparency: the App Store refuses an icon that has any. */
function opaquePng(image) {
  const { width, height } = image.getSize()
  const pixels = image.toBitmap()
  const rows = Buffer.alloc(height * (width * 3 + 1))
  for (let y = 0, to = 0; y < height; y++) {
    rows[to++] = 0
    for (let x = 0; x < width; x++) {
      const from = (y * width + x) * 4
      rows[to++] = pixels[from + 2]
      rows[to++] = pixels[from + 1]
      rows[to++] = pixels[from]
    }
  }
  const chunk = (name, data) => {
    const body = Buffer.concat([Buffer.from(name), data])
    const out = Buffer.alloc(body.length + 8)
    out.writeUInt32BE(data.length, 0)
    body.copy(out, 4)
    out.writeUInt32BE(crc32(body), body.length + 4)
    return out
  }
  const header = Buffer.alloc(13)
  header.writeUInt32BE(width, 0)
  header.writeUInt32BE(height, 4)
  header.set([8, 2, 0, 0, 0], 8)
  return Buffer.concat([
    Buffer.from('\x89PNG\r\n\x1a\n', 'latin1'),
    chunk('IHDR', header),
    chunk('IDAT', deflateSync(rows, { level: 9 })),
    chunk('IEND', Buffer.alloc(0))
  ])
}

/** An icon cannot be shown inside the app, so that each has a small picture as well. */
function save(name, image, icon) {
  const info = { author: 'xcode', version: 1 }
  const write = (folder, png, about) => {
    mkdirSync(join(assets, folder), { recursive: true })
    if (png) writeFileSync(join(assets, folder, 'icon.png'), png)
    writeFileSync(
      join(assets, folder, 'Contents.json'),
      JSON.stringify({ images: [about], info }) + '\n'
    )
  }
  write(`${name}.appiconset`, icon && opaquePng(image), {
    filename: 'icon.png',
    idiom: 'universal',
    platform: 'ios',
    size: '1024x1024'
  })
  write(`${name}-Picture.imageset`, opaquePng(image.resize({ width: 192, quality: 'best' })), {
    filename: 'icon.png',
    idiom: 'universal'
  })
}

app
  .whenReady()
  .then(async () => {
    const window = new BrowserWindow({
      show: false,
      frame: false,
      webPreferences: { offscreen: true }
    })
    window.setContentSize(1024, 1024)
    for (const [name, sheets] of Object.entries(ICONS)) {
      await window.loadURL('data:text/html;charset=utf-8,' + encodeURIComponent(page(sheets)))
      await new Promise((resolve) => setTimeout(resolve, 800))
      const image = await window.capturePage()
      if (image.getSize().width !== 1024 || image.getSize().height !== 1024)
        throw new Error('not 1024 x 1024')
      save(name, image, true)
    }
    save(
      'AppIcon-Pattern',
      nativeImage.createFromPath(join(assets, 'AppIcon-Pattern.appiconset/icon.png')),
      false
    )
    app.exit()
  })
  .catch((error) => {
    console.error(error)
    app.exit(1)
  })
