// Runs in the page of a book, in the app's UI test and in check-page.cjs: how many lines there are,
// which are not whole between the margins of one page, and how many headings end a page alone. `return` is for the caller that wraps it.
const { paddingTop, paddingBottom } = getComputedStyle(document.documentElement)
const range = document.createRange()
const texts = document.createTreeWalker(document.body, NodeFilter.SHOW_TEXT)
const boxes = []
while (texts.nextNode()) {
  // Chromium draws the rows of a table whole but gives wrong places for them at a page's edge.
  if (texts.currentNode.parentElement.closest('table')) continue
  range.selectNodeContents(texts.currentNode)
  boxes.push(...range.getClientRects())
}
const lines = boxes.filter((b) => b.width && b.height < innerHeight / 2)
const pageOf = (x) => Math.floor((x + scrollX) / innerWidth)
// The box of a letter may be a little higher than its line, and an exponent in the first line of a
// page reaches a few pixels into the margin, where nothing cuts it.
const spare = (b) => Math.max(4, b.height / 10)
const cut = lines.filter(
  (b) =>
    b.top < parseFloat(paddingTop) - spare(b) ||
    b.bottom > innerHeight - parseFloat(paddingBottom) + spare(b) ||
    pageOf(b.left + 1) !== pageOf(b.right - 1)
)
const nodes = []
texts.currentNode = texts.root
while (texts.nextNode()) if (texts.currentNode.data.trim()) nodes.push(texts.currentNode)
const pageAt = (node, last) => {
  range.selectNodeContents(node)
  const all = [...range.getClientRects()].filter((b) => b.width)
  const b = last ? all.at(-1) : all[0]
  return b && pageOf(b.left + 1)
}
const alone = nodes.filter((node, i) => {
  const heading = node.parentElement.closest('.held')
  const next = nodes[i + 1]
  return heading && next && !heading.contains(next) && pageAt(node, true) !== pageAt(next)
}).length
const place = (b) => [b.left + scrollX, b.top, b.width, b.height].map(Math.round).join(' ')
return `${cut.length} of ${lines.length} lines cut ${cut.slice(0, 5).map(place).join(', ')}, ${alone} alone`
