# Contributing

These guidelines only describe what no tool checks: the conventions enforced by configuration files or by the checks of pull requests are not restated, and the messages of the checks explain how to fix failures.

## Principles

These principles guide every contribution:

- Keep every decision auditable: record its rationale once, where it belongs (the RFC for a design decision, the commit message for a change), and link to it elsewhere.
- Before adopting a new approach, check how established projects solve the same problem.
- Cite the source of every claim about other work (papers, documentation, languages, projects) with a link on its name in the text, so that it can be checked.
- Keep everything consistent: file layout, naming, wording and terms.
  When a convention or a term changes, apply it everywhere it is used in the same change.
- Never choose a solution that increases debt of any kind: technical, documentation, consistency or process.
  The extra work a better solution requires is not a reason to settle for a worse one.
  When some debt cannot be avoided, make it explicit in an issue.
- Favor the default configuration of tools and widely established conventions; only deviate from them with a clear reason, documented where the deviation is made.

## Style

Every text of the repository follows this style:

- Write in US English: documentation, comments, commit messages, issues and pull requests.
- In [Markdown](https://github.github.com/gfm/) and [AsciiDoc](https://docs.asciidoctor.org/asciidoc/latest/) files, write one sentence per line, without wrapping lines at a fixed length, so that editing a sentence only changes its own line.
  A sentence too long to read on one line is probably too long.
- Give every section of a Markdown or AsciiDoc file, whatever its level, at least one sentence of its own before its first subsection, which tells what the section holds.
- Introduce every list, table and figure with a sentence before it.
- Keep the items of a list in their own order when they have one, and sort alphabetically only the lists whose items have none.
- Start the [README](README.md) with one short sentence saying what the repository is, and copy it verbatim as the description of [the repository on GitHub](https://github.com/sic-lang/rfcs).

## RFCs

An RFC records a decision with its rationale, and is created, written and changed by these rules.

### Creating an RFC

An RFC is created in four steps:

1. Copy [`0000-template.adoc`](0000-template.adoc) to the directory [`text/`](text/) as `0000-short-name.adoc`, and fill it in.
2. Open a pull request: the RFC is discussed in it.
3. Rename the file after the number of the pull request, on four digits (`text/0042-short-name.adoc`), and link the pull request in its header.
4. The pull request is merged if the RFC is accepted, and closed if it is rejected.

### Writing an RFC

An RFC follows these rules, in addition to the [style](#style) of every text:

- Write an RFC in AsciiDoc, and each formula in [LaTeX](https://www.latex-project.org/), in the forms that the checks read: inline as `latexmath:[x \in A]`, with a backslash before each closing bracket that the formula holds, as `latexmath:[[a, b\]]`, and before each `+` that would open an [inline passthrough](https://docs.asciidoctor.org/asciidoc/latest/pass/pass-macro/), as `latexmath:[{\+^{\mu}}]`, and in a block as a [passthrough block](https://docs.asciidoctor.org/asciidoc/latest/pass/pass-block/) of the style `latexmath`: a line `[latexmath]`, then the source between two lines `++++`.
- Write a diagram in [Mermaid](https://mermaid.js.org/) as a [listing block](https://docs.asciidoctor.org/asciidoc/latest/verbatim/listing-blocks/) of the style `mermaid`, which the book draws.
- Keep an RFC independent of how its content is proved or modeled: state no proof and no technique of proof, and never mention the [formalization](https://github.com/sic-lang/sic), which cites the RFCs; only an RFC about the formalization names its encoding, still without a proof.
- Let the text of an RFC stand on its own: never mention the RFCs or the pull requests that it replaces, whose history its pull request may tell, and describe each alternative for itself.
- Explain a construct, in the text that defines it, by its own rules, never by comparison with another construct, whose differences the comparison hides.
- Give every notation a single meaning: a notation shared by several definitions hides the cases where one of them is missing.
- Give each concept a single word, in the prose as in the notation, so that two concepts never share a word.
- Name every definition, formula and rule, so that its formalization can be related to it.
- State every claim that the formalization must verify, a property or a statement of non-completeness included, as a named formula or a named rule, never as prose alone.
- State such a claim in general, with a generic witness, rather than with a declaration made for it, on which the claim would then depend.
- Name a formula that states a non-completeness with the prefix `incomplete_`.
- State every condition of a rule, its levels, sorts and freshness included, as a premise or a side condition, and leave to the prose only its intuition and its conventions: a condition left in prose is easily missed.
- Mention a sort in a premise only when the rule uses it: a sort that the rule does not use is a condition that it does not need.
- Write a premise that a declaration of the signature has a given form as two premises: that the declaration is in the signature, then its equality with the form, on the lines below `{=}`.
- Write a formula too long for one line, about 80 characters, the width of a page on GitHub, as a prefix tree rather than shorten it by naming its parts: its operator alone on a line, then its operands on the lines below, indented, each written the same way.
- Write an operator alone on its line without the spaces that [TeX](https://tug.org/) puts around a relation, such as `\text{⟺}` in place of `\iff`, so that the line does not look indented.
- Enclose in braces an inline formula that has a relation, an operator, a punctuation or a space, as `latexmath:[{\Sigma \vdash t \longrightarrow u}]`: the book breaks such a formula at the end of a line, where its [MathJax](https://www.mathjax.org/) chooses, while it never breaks a group.
- Split an RFC too long for one file into annexes, the files of the directory named after it, each starting with its number on two digits, and let an annex link only to itself and to the annexes before it, on which it builds, so that the annexes read in order; the main document links to all of them.
- Say, right after the first sentence of each annex, the annexes on which it builds.
- Let no annex state an example that illustrates the type system.
- Put every point that an RFC defers or leaves open in its section [Unresolved Questions](0000-template.adoc#unresolved-questions), in the change that defers it.

The text of [RFC 0036](https://github.com/sic-lang/rfcs/pull/36) and its pull request never present the type system as layers or pillars, cite [RFC 0013](https://github.com/sic-lang/rfcs/pull/13) for a goal only, never for its layers, and never mention the refinement of the specifications, which is not part of the type system.
They never present its grade `affine / linear` as a drawback or a cost.
When a deliverable uses, as an ownership, a constant without use at run time, report that use on the issue of its task, so that the choice of a constant ownership for the results of the recursive destructors can be reconsidered.

### Changing an Accepted RFC

An accepted RFC is never deleted nor renumbered, and only receives very minor amendments, such as fixing a typo.
A substantial change is a new RFC, which supersedes the old one: a note is added at the top of the old RFC, linking to the new one.
An RFC withdrawn without a successor receives instead a note at its top that says that it no longer applies, linking to the issue that records the withdrawal and its reasons.

## Pull Requests

Pull requests follow these rules:

- The [merge queue](https://docs.github.com/en/repositories/configuring-branches-and-merges-in-your-repository/configuring-pull-request-merges/managing-a-merge-queue) merges a pull request with a merge commit once its merge with `main` passes the checks, and the commits it brings are exactly the ones that were reviewed.
- Never rewrite the history of a pull request once pushed: make every change, including those asked by the review, a new commit, meaningful on its own, so that the review stays readable.
- A pull request needs no update from `main`, since the merge queue checks its merge with `main`.
  When it conflicts with `main`, merge `main` into it (`git merge --signoff origin/main`) and resolve the conflict in that merge commit.

## Development Environment

Install [Nix](https://nixos.org/), with [flakes](https://nix.dev/concepts/flakes) enabled, on Linux (x86_64 or aarch64) or macOS (Apple silicon).
`nix develop` provides every tool the checks use, at the versions of the [nixpkgs](https://github.com/NixOS/nixpkgs) commit pinned by [`flake.lock`](flake.lock).
With [direnv](https://direnv.net/), [`.envrc`](.envrc) loads it when entering the repository, once allowed with `direnv allow` after reading it.

`nix run '.#build-site'` builds the book of the RFCs, the site that [GitHub Pages](https://docs.github.com/en/pages) publishes, into `book/`, whose `book/index.html` shows it as it will be published.

[`flake.nix`](flake.nix) builds its checks and setups with the modules of [devkit](https://github.com/sic-lang/devkit), whose [skills](https://github.com/sic-lang/devkit/tree/main/skills) describe those that the modules provide.
`nix run '.#setup'` runs every setup you confirm, and `nix run '.#setup-<name>'` one of them.
The flake adds `setup-vscode`, which writes the recommended extensions and settings of [VS Code](https://code.visualstudio.com/) to `.vscode/`, a directory that [Git](https://git-scm.com/) ignores.
It never overwrites a file that differs from the recommended one unless given `--force`, so that the files are yours to customize.

[Claude Code](https://code.claude.com/docs/en/overview) reads devkit's skills from its plugin, which each clone installs as the [`claude-code` skill](https://github.com/sic-lang/devkit/blob/main/skills/claude-code/SKILL.md) describes.

## Checks

`nix run '.#check'` runs every check of the pull requests, and `nix run '.#check-<name>'` one of them, such as `nix run '.#check-reuse'`.

## Contributions of Agents

Contributors may have AI agents prepare, submit and integrate contributions on their behalf.
The person for whom the agents work answers for everything that they submit and integrate.
Signing off a commit certifies the [Developer Certificate of Origin](#developer-certificate-of-origin), not a review of the commit.

## Developer Certificate of Origin

By signing off a commit, you certify that you have the right to submit it under the license of the repository, as described by the [Developer Certificate of Origin 1.1](https://developercertificate.org/).

Trailers end the commit message, sorted alphabetically (for example, `Co-Authored-By`, then `Signed-off-by`): write the other trailers at the end of the message, and let `git commit -s` add the sign-off after them.
