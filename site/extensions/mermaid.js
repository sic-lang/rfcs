'use strict'

// The extension writes each block of the style mermaid as an element of the class mermaid, which
// Mermaid draws in the browser.
module.exports.register = function (registry) {
  registry.block('mermaid', function () {
    this.onContexts('listing', 'literal')
    this.process((parent, reader) => {
      const source = reader
        .getString()
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
      return this.createBlock(parent, 'pass', `<pre class="mermaid">${source}</pre>`)
    })
  })
}
