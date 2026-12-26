'use strict'

const fs = require('node:fs')
const vm = require('node:vm')

// The extension logs an error for each formula of a page that the MathJax of the book refuses or
// does not find, or that its source does not write, with the configuration of the book, so that
// the failure level of the build fails it.
function register ({ config }) {
  const logger = this.getLogger('check-formulas')
  const sources = new Map()
  this.once('contentClassified', ({ contentCatalog }) => {
    for (const page of contentCatalog.getPages((page) => page.out)) {
      sources.set(page, page.contents.toString())
    }
  })
  this.once('documentsConverted', async ({ contentCatalog }) => {
    const MathJax = await loadMathJax(config.mathjax, config.configuration)
    for (const page of contentCatalog.getPages((page) => page.out)) {
      const { formulas, unfound, unwritten } = await checkPage(
        MathJax,
        page.contents.toString(),
        sources.get(page)
      )
      for (const { math, error } of formulas) {
        if (error) logger.error({ file: page.src }, `${error} in the formula: ${math}`)
      }
      for (const text of unfound) {
        logger.error({ file: page.src }, `MathJax finds no formula in: ${text}`)
      }
      for (const math of unwritten) {
        logger.error(
          { file: page.src },
          `The source writes no formula ${math}: escape the + that opens a passthrough as \\+.`
        )
      }
    }
  })
}

// loadMathJax returns MathJax in Node.js, from its directory mathjax, configured as in the browser
// by the file configuration, with its TeX input only, and with the errors thrown rather than
// written into the formula.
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

// checkPage returns the formulas of a page converted from the AsciiDoc source, found as MathJax
// finds them in the browser, in order, each with the message of the error that MathJax raises when
// it compiles it, or null.
async function checkPage (MathJax, html, source) {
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
  return {
    formulas,
    unfound: unfound(strings, found),
    unwritten: unwritten(formulas, source),
  }
}

// unfound returns the texts that start with an opening delimiter or an inline formula of AsciiDoc
// outside every formula found, up to the closing delimiter or bracket that follows it: a formula
// that the book shows as text, such as one with an unbalanced brace, or one that a passthrough
// takes.
function unfound (strings, found) {
  const texts = []
  strings.forEach((string, n) => {
    const inString = found.filter((formula) => formula.n === n)
    for (const { 0: open, index } of string.matchAll(OPENING)) {
      if (inString.some((formula) => formula.start.n <= index && index < formula.end.n)) continue
      const text = string.slice(index)
      const close = text.match(open.startsWith('\\') ? /\\[)\]]/ : /\]/)
      texts.push(close ? text.slice(0, close.index + close[0].length) : text)
    }
  })
  return texts
}

// unwritten returns the inline formulas found that the source does not write, as Asciidoctor reads
// an inline formula, with a closing bracket and an opening + escaped, but not as a passthrough.
// Asciidoctor takes the passthroughs out of a paragraph before its formulas, so a + of a formula
// can open a passthrough that takes the text up to the next +, in a formula or not.
function unwritten (formulas, source) {
  const written = new Set()
  for (const [macro, , , math] of source.matchAll(STEM_MACRO)) {
    if (!macro.startsWith('\\')) written.add(math.replaceAll('\\]', ']').replaceAll('\\+', '+'))
  }
  return formulas
    .filter(({ math, display }) => !display && !written.has(math))
    .map(({ math }) => math)
}

// OPENING matches the opening delimiters of a formula, and the start of an inline formula of
// AsciiDoc.
const OPENING = /\\[([]|(?:stem|(?:latex|ascii)math):\[/g

// STEM_MACRO is the regular expression InlineStemMacroRx with which Asciidoctor reads an inline
// formula.
const STEM_MACRO = /\\?(stem|(?:latex|ascii)math):([a-z]+(?:,[a-z-]+)*)?\[([\s\S]*?[^\\])\]/g

module.exports = { checkPage, loadMathJax, register }
