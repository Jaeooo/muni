// The page of the iOS app (ios/web), with the converters it needs from the desktop app.
const { cpSync, mkdirSync, rmSync, statSync } = require('node:fs')
const path = require('node:path')
const esbuild = require('esbuild')

const here = (file) => path.join(__dirname, '..', file)
/** Kinds that the iOS app does not open: their libraries stay out. */
const LEFT_OUT =
  /^(xlsx|mammoth|(node:)?crypto|reamkit|odf-kit\/.*|officecrypto-tool|@file-viewer\/ppt.*|\.\/(hwp|pictures|document-pages))$|\?url$/

const plugin = {
  name: 'muni-ios',
  setup(build) {
    build.onResolve({ filter: LEFT_OUT }, ({ path }) => ({ path, namespace: 'left-out' }))
    build.onLoad({ filter: /.*/, namespace: 'left-out' }, () => ({
      contents: 'module.exports = {}'
    }))
    // As in vite.tauri.config.ts.
    build.onResolve({ filter: /^(node:)?fs(\/promises)?$/ }, () => ({
      path: here('src/tauri/node/fs.ts')
    }))
    build.onResolve({ filter: /^(node:)?(path|url|zlib|timers)$/ }, ({ path }) => ({
      path: here(`src/tauri/node/${path.replace('node:', '')}.ts`)
    }))
    build.onResolve({ filter: /^(buffer|events)$/ }, ({ path }) => ({
      path: here(`node_modules/${path}/${path === 'buffer' ? 'index' : path}.js`)
    }))
  }
}

async function buildIosWeb(out = here('ios/build/web')) {
  rmSync(out, { recursive: true, force: true })
  mkdirSync(out, { recursive: true })
  const { metafile } = await esbuild.build({
    entryPoints: [here('ios/web/reader.ts')],
    outfile: path.join(out, 'reader.js'),
    bundle: true,
    format: 'iife',
    globalName: 'muni',
    platform: 'browser',
    mainFields: ['browser', 'module', 'main'],
    target: 'safari17',
    minify: true,
    metafile: true,
    plugins: [plugin]
  })
  for (const file of ['reader.html', 'reader.css', 'muni.css'])
    cpSync(here(`ios/web/${file}`), path.join(out, file))
  const font = here('node_modules/@fontsource-variable/noto-serif-kr')
  cpSync(path.join(font, 'index.css'), path.join(out, 'fonts/index.css'))
  cpSync(path.join(font, 'files'), path.join(out, 'fonts/files'), { recursive: true })
  cpSync(path.join(font, 'LICENSE'), path.join(out, 'fonts/LICENSE'))
  console.log(`reader.js ${Math.round(statSync(path.join(out, 'reader.js')).size / 1024)} KB`)
  return metafile
}

module.exports = { buildIosWeb }
if (require.main === module) {
  buildIosWeb().then((metafile) => {
    if (!process.argv.includes('--sizes')) return
    const sizes = {}
    for (const [file, { bytesInOutput }] of Object.entries(
      Object.values(metafile.outputs)[0].inputs
    )) {
      const name = /node_modules\/((?:@[^/]+\/)?[^/]+)/.exec(file)?.[1] ?? file
      sizes[name] = (sizes[name] ?? 0) + bytesInOutput
    }
    console.log(
      Object.entries(sizes)
        .sort((a, b) => b[1] - a[1])
        .slice(0, 15)
    )
  })
}
