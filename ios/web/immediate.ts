// JSZip waits for `setImmediate` between its steps. The one it brings sends messages to its own
// window, which is not sure to work in the separate world that the app's script runs in.
Object.assign(globalThis, {
  setImmediate: (run: (...values: unknown[]) => void, ...values: unknown[]) =>
    queueMicrotask(() => run(...values))
})
