/* eslint-disable @typescript-eslint/no-require-imports */
// Draws the app icons that can be chosen: `npx electron ios/icons.cjs`.
const { app, BrowserWindow } = require('electron')
const { mkdirSync, writeFileSync } = require('node:fs')
const { join } = require('node:path')
const { crc32, deflateSync } = require('node:zlib')

if (process.env.UD) app.setPath('userData', process.env.UD)
app.commandLine.appendSwitch('force-device-scale-factor', '1')
const assets = join(__dirname, 'Muni/Assets.xcassets')

// The cover of a book: its ground from top to bottom, the ribbon from its light end to its deep end,
// and the shade and the light of the groove beside the spine.
const PAPER = { ground: ['#fdfbf6', '#f3eee3'], shade: '#6b5f486b', light: '#ffffff' }
const INK = { ...PAPER, ribbon: ['#6a6a6f', '#2b2b2e', '#111112'] }
const NIGHT = {
  ground: ['#2c2c2c', '#0f0f0f'],
  shade: '#000000b3',
  light: '#ffffff2e',
  ribbon: ['#ffffff', '#ececec', '#c4c4c4']
}
const RED = { ...PAPER, ribbon: ['#ff8a66', '#ee4527', '#a81f12'] }

/** Runs in the page and gives the finished drawing to its canvas. */
function draw({ ground, shade, light, ribbon }) {
  const size = 1024
  const layer = () => {
    const canvas = document.createElement('canvas')
    canvas.width = canvas.height = size
    return canvas.getContext('2d')
  }
  const blend = (context, stops, ...line) => {
    const gradient = context.createLinearGradient(...line)
    for (const [at, color] of stops) gradient.addColorStop(at, color)
    context.fillStyle = gradient
  }
  const cover = document.querySelector('canvas').getContext('2d')
  blend(
    cover,
    [
      [0, ground[0]],
      [1, ground[1]]
    ],
    0,
    0,
    0,
    size
  )
  cover.fillRect(0, 0, size, size)
  const clear = (color) => color.slice(0, 7) + '00'
  blend(
    cover,
    [
      [0, clear(shade)],
      [0.55, shade],
      [0.72, clear(shade)]
    ],
    136,
    0,
    178,
    0
  )
  cover.fillRect(136, 0, 42, size)
  blend(
    cover,
    [
      [0, clear(light)],
      [0.3, light],
      [1, clear(light)]
    ],
    160,
    0,
    178,
    0
  )
  cover.fillRect(160, 0, 18, size)

  // The ribbon has a fine grain; the same numbers every time keep the files the same.
  let seed = 7
  const random = () => (seed = (seed * 16807) % 2147483647) / 2147483647
  const colors = ribbon.map((color) => [1, 3, 5].map((at) => parseInt(color.slice(at, at + 2), 16)))
  const cloth = layer()
  const image = cloth.createImageData(size, size)
  for (let y = 0; y < size; y++)
    for (let x = 0; x < size; x++) {
      const depth = Math.min(1.999, Math.max(0, (y / 760 + (610 - x) / 900) * 2))
      const [from, to] = [colors[Math.floor(depth)], colors[Math.floor(depth) + 1]]
      const grain = (random() - 0.5) * 22
      for (let part = 0; part < 3; part++)
        image.data[(y * size + x) * 4 + part] =
          from[part] + (to[part] - from[part]) * (depth % 1) + grain
      image.data[(y * size + x) * 4 + 3] = 255
    }
  cloth.putImageData(image, 0, 0)
  cloth.globalCompositeOperation = 'destination-in'
  cloth.fill(
    new Path2D('M430-80H790V684Q790 742 744 708L636 628Q610 609 584 628L476 708Q430 742 430 684Z')
  )
  cover.drawImage(cloth.canvas, 0, 0)
}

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
function save(name, image, dark) {
  const info = { author: 'xcode', version: 1 }
  const write = (folder, images) => {
    writeFileSync(join(assets, folder, 'Contents.json'), JSON.stringify({ images, info }) + '\n')
  }
  const put = (folder, filename, png, about) => {
    writeFileSync(join(assets, folder, filename), png)
    return { filename, idiom: 'universal', ...about }
  }
  const about = { platform: 'ios', size: '1024x1024' }
  mkdirSync(join(assets, `${name}.appiconset`), { recursive: true })
  mkdirSync(join(assets, `${name}-Picture.imageset`), { recursive: true })
  write(`${name}.appiconset`, [
    put(`${name}.appiconset`, 'icon.png', opaquePng(image), about),
    ...(dark
      ? [
          put(`${name}.appiconset`, 'dark.png', opaquePng(dark), {
            ...about,
            appearances: [{ appearance: 'luminosity', value: 'dark' }]
          })
        ]
      : [])
  ])
  const picture = opaquePng(image.resize({ width: 192, quality: 'best' }))
  write(`${name}-Picture.imageset`, [put(`${name}-Picture.imageset`, 'icon.png', picture)])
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
    const icon = async (look) => {
      await window.loadURL(
        'data:text/html,<body style="margin:0"><canvas width="1024" height="1024" style="display:block">'
      )
      await window.webContents.executeJavaScript(`(${draw})(${JSON.stringify(look)})`)
      await new Promise((resolve) => setTimeout(resolve, 500))
      const image = await window.capturePage()
      if (image.getSize().width !== 1024 || image.getSize().height !== 1024)
        throw new Error('not 1024 x 1024')
      return image
    }
    const night = await icon(NIGHT)
    // The first icon turns dark together with the home screen.
    save('AppIcon', await icon(INK), night)
    save('AppIcon-Dark', night)
    save('AppIcon-Red', await icon(RED))
    app.exit()
  })
  .catch((error) => {
    console.error(error)
    app.exit(1)
  })
