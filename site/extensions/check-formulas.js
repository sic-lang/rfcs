'use strict'

const fs = require('node:fs')
const vm = require('node:vm')

// Logs an error for each formula of a page that the MathJax of the book refuses or does not find,
// with the configuration of the book, so that the failure level of the build fails it.
// The formulas are found in the converted pages as MathJax finds them in the browser.
module.exports.register = function ({ config }) {
  const logger = this.getLogger('check-formulas')
  this.once('documentsConverted', async ({ contentCatalog }) => {
    const MathJax = await loadMathJax(config.mathjax, config.configuration)
    for (const page of contentCatalog.getPages((page) => page.out)) {
      const document = MathJax.startup.getDocument(page.contents.toString())
      const [strings] = document.domStrings.find(document.adaptor.body(document.document))
      const formulas = document.inputJax[0].findMath(strings)
      for (const formula of formulas) {
        try {
          await MathJax.tex2mmlPromise(formula.math, { display: formula.display })
        } catch (error) {
          logger.error({ file: page.src }, `${error.message} in the formula: ${formula.math}`)
        }
      }
      for (const text of unfound(strings, formulas)) {
        logger.error({ file: page.src }, `MathJax finds no formula in: ${text}`)
      }
    }
  })
}

// MathJax in Node.js, configured as in the browser, with its TeX input only, and the errors thrown
// rather than written into the formula.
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

// The texts that start with an opening delimiter outside every formula found, up to the closing
// delimiter that follows it: a formula that MathJax shows as text, such as one with an unbalanced
// brace.
function unfound (strings, formulas) {
  const texts = []
  strings.forEach((string, n) => {
    const found = formulas.filter((formula) => formula.n === n)
    for (const { index } of string.matchAll(/\\[([]/g)) {
      if (found.some((formula) => formula.start.n <= index && index < formula.end.n)) continue
      const close = string.slice(index).search(/\\[)\]]/)
      texts.push(close < 0 ? string.slice(index) : string.slice(index, index + close + 2))
    }
  })
  return texts
}
