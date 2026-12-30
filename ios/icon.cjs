/* eslint-disable @typescript-eslint/no-require-imports */
// Draws the app icon: `npx electron ios/icon.cjs`.
const { app, BrowserWindow } = require('electron')
const { writeFileSync } = require('node:fs')
const { join } = require('node:path')
const { crc32, deflateSync } = require('node:zlib')

if (process.env.UD) app.setPath('userData', process.env.UD)
app.commandLine.appendSwitch('force-device-scale-factor', '1')
const icon = join(__dirname, 'Muni/Assets.xcassets/AppIcon.appiconset')

/** An open book of milk glass on black. Runs in the page and draws on its canvas. */
function drawBook() {
  const size = 1024
  const paper = document.querySelector('canvas').getContext('2d')
  const fall = (from, to, colors) => {
    const gradient = paper.createLinearGradient(0, from, 0, to)
    colors.forEach((color, i) => gradient.addColorStop(i / (colors.length - 1), color))
    return gradient
  }
  const book = new Path2D(
    'M506 330C425.5 262 298.3 240 186 258Q150 264 150 300V700Q150 736 188.1 731C308.9 716 419.1 740 506 800Z' +
      'M518 330C598.5 262 725.7 240 838 258Q874 264 874 300V700Q874 736 835.9 731C715.1 716 604.9 740 518 800Z'
  )
  paper.fillStyle = fall(0, size, ['#1c1c1c', '#0a0a0a'])
  paper.fillRect(0, 0, size, size)
  // Its shadow: a wide one below and a close one.
  paper.fillStyle = '#00000080'
  for (const [blur, down] of [
    [32, 35],
    [7, 7]
  ]) {
    paper.filter = `blur(${blur}px)`
    paper.translate(0, down)
    paper.fill(book)
    paper.resetTransform()
  }
  paper.filter = 'none'
  paper.fillStyle = fall(230, 800, ['#ffffff', '#f8f8f8', '#e9e9e9', '#d9d9d9', '#d0d0d0'])
  paper.fill(book)
  // Light on the edges: what is outside the book, blurred into it.
  const outside = document.createElement('canvas')
  outside.width = outside.height = size
  const around = outside.getContext('2d')
  around.fillStyle = '#ffffff'
  around.fillRect(0, 0, size, size)
  around.globalCompositeOperation = 'destination-out'
  around.fill(book)
  paper.clip(book)
  paper.filter = 'blur(5px)'
  paper.drawImage(outside, 0, 4)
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

app
  .whenReady()
  .then(async () => {
    const window = new BrowserWindow({
      show: false,
      frame: false,
      webPreferences: { offscreen: true }
    })
    window.setContentSize(1024, 1024)
    await window.loadURL(
      'data:text/html,<body style="margin:0"><canvas width="1024" height="1024" style="display:block">'
    )
    await window.webContents.executeJavaScript(`(${drawBook})()`)
    await new Promise((resolve) => setTimeout(resolve, 500))
    const image = await window.capturePage()
    if (image.getSize().width !== 1024 || image.getSize().height !== 1024)
      throw new Error('not 1024 x 1024')
    // The same for a dark home screen, for which iOS would otherwise make its own.
    for (const name of ['icon.png', 'dark.png']) writeFileSync(join(icon, name), opaquePng(image))
    app.exit()
  })
  .catch((error) => {
    console.error(error)
    app.exit(1)
  })
