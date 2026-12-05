// The configuration of MathJax in the book, which the check of the formulas also reads.
window.MathJax = {
  // The font of MathJax, which the book serves next to MathJax.
  loader: { paths: { fonts: '[mathjax]/..' } },
  // The classes that Asciidoctor gives to a block that its formulas leave to the text.
  options: { ignoreHtmlClass: 'nostem|nolatexmath' },
  tex: {
    // The delimiters that Asciidoctor writes around a formula, and only them.
    displayMath: [['\\[', '\\]']],
    inlineMath: [['\\(', '\\)']],
    // An undefined command is an error, which the check refuses, rather than red text.
    packages: { '[-]': ['noundefined'] },
  },
}
