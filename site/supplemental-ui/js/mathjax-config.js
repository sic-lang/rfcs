// This file configures MathJax in the book, and the check of the formulas also reads it.
window.MathJax = {
  // The book serves the font of MathJax next to MathJax.
  loader: { paths: { fonts: '[mathjax]/..' } },
  // Asciidoctor gives these classes to a block that its formulas leave to the text.
  options: { ignoreHtmlClass: 'nostem|nolatexmath' },
  tex: {
    // Asciidoctor writes these delimiters, and only them, around a formula.
    displayMath: [['\\[', '\\]']],
    inlineMath: [['\\(', '\\)']],
    // An undefined command is an error, which the check refuses, rather than red text.
    packages: { '[-]': ['noundefined'] },
  },
}
