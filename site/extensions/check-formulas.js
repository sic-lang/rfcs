'use strict'

const fs = require('node:fs')
const vm = require('node:vm')

// Logs an error for each formula of a page that the MathJax of the book refuses or does not find,
// with the configuration of the book, so that the failure level of the build fails it.
function register ({ config }) {
  const logger = this.getLogger('check-formulas')
  this.once('documentsConverted', async ({ contentCatalog }) => {
    const MathJax = await loadMathJax(config.mathjax, config.configuration)
    for (const page of contentCatalog.getPages((page) => page.out)) {
      const { formulas, unfound } = await checkPage(MathJax, page.contents.toString())
      for (const { math, error } of formulas) {
        if (error) logger.error({ file: page.src }, `${error} in the formula: ${math}`)
      }
      for (const text of unfound) {
        logger.error({ file: page.src }, `MathJax finds no formula in: ${text}`)
      }
    }
  })
}

// MathJax in Node.js, from its directory mathjax, configured as in the browser by the file
// configuration, with its TeX input only, and the errors thrown rather than written into the
// formula.
async function loadMathJax (mathjax, configuration) {
  const browser = {}
  vm.runInNewContext(fs.readFileSync(configuration, 'utf8'), { window: browser })
  const { options, tex } = JSON.parse(JSON.stringify(browser.MathJax))
  return require(mathjax).init({
    loader: { load: ['input/tex', 'adaptors/liteDOM'] },
    options,
    startup: { typeset: false },
    tex: {
      ...tex,
      formatError: (_, error) => {
        throw error
      },
    },
  })
}

// The formulas of a converted page, found as MathJax finds them in the browser, in order, each with
// the message of the error that MathJax raises when it compiles it, or null; and the texts that
// start with an opening delimiter outside every formula found, up to the closing delimiter that
// follows it: a formula that MathJax shows as text, such as one with an unbalanced brace.
async function checkPage (MathJax, html) {
  const document = MathJax.startup.getDocument(html)
  const [strings] = document.domStrings.find(document.adaptor.body(document.document))
  const found = document.inputJax[0].findMath(strings)
  const formulas = []
  for (const { math, display } of found) {
    let error = null
    try {
      await MathJax.tex2mmlPromise(math, { display })
    } catch (thrown) {
      error = thrown.message
    }
    formulas.push({ math, display, error })
  }
  return { formulas, unfound: unfound(strings, found) }
}

function unfound (strings, found) {
  const texts = []
  strings.forEach((string, n) => {
    const inString = found.filter((formula) => formula.n === n)
    for (const { index } of string.matchAll(/\\[([]/g)) {
      if (inString.some((formula) => formula.start.n <= index && index < formula.end.n)) continue
      const close = string.slice(index).search(/\\[)\]]/)
      texts.push(close < 0 ? string.slice(index) : string.slice(index, index + close + 2))
    }
  })
  return texts
}

module.exports = { checkPage, loadMathJax, register }
