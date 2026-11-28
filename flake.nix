{
  description = "Development environment of the Sic RFCs";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-parts = {
      url = "github:hercules-ci/flake-parts";
      inputs.nixpkgs-lib.follows = "nixpkgs";
    };
    devkit = {
      url = "github:sic-lang/devkit";
      inputs.flake-parts.follows = "flake-parts";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    inputs:
    inputs.flake-parts.lib.mkFlake { inherit inputs; } {
      imports = with inputs.devkit.flakeModules; [
        checks
        claude-code
        commands
        commits
        editorconfig
        envrc
        files
        github-actions
        licenses
        nix
        setups
        shell
        yaml
      ];
      # The popular systems for which all the tools are in nixpkgs' binary cache.
      systems = [
        "aarch64-darwin"
        "aarch64-linux"
        "x86_64-linux"
      ];
      perSystem =
        {
          config,
          lib,
          pkgs,
          ...
        }:
        let
          inherit (config.devkit) mkCommand mkSetup;
          inherit (config.devkit.formats) json;
          # Mermaid 12, in place of the Mermaid 11.6.0 that mdbook-mermaid 0.17.1 bundles, whose
          # layout stretches the boxes of the subgraphs far wider than their nodes.
          mermaidJs = pkgs.fetchurl {
            url = "https://cdn.jsdelivr.net/npm/mermaid@12.2.0/dist/mermaid.min.js";
            hash = "sha256-qKam+AWwdKgmGiglyG+ZyAVKyzs19Qu34kpPnyw8O58=";
          };
          # Builds the RFC book into book/: src/ links the README as the introduction and every
          # entry of text/, and its SUMMARY.md lists the RFCs in the order of their file names, that
          # is of their numbers, which never change: an accepted RFC is never renumbered.
          # The annexes of an RFC, in the directory named after it, are its subchapters, in the
          # order of their file names, which start with their numbers.
          buildSite = mkCommand {
            name = "build-site";
            packages = [
              pkgs.gnugrep
              pkgs.mdbook
              pkgs.mdbook-katex
              pkgs.mdbook-mermaid
            ];
            text = ''
              rm -rf src
              mkdir src
              ln -s ../README.md src/introduction.md
              ln -s ../LICENSES src/LICENSES
              for entry in text/*; do
                ln -s "../$entry" "src/''${entry#text/}"
              done
              # An RFC without annexes has no directory, whose pattern then matches nothing.
              shopt -s nullglob
              {
                printf '[Introduction](introduction.md)\n\n'
                for file in text/*.md; do
                  name=''${file#text/}
                  printf -- '- [%s](%s)\n' "''${name%.md}" "$name"
                  for annex in "''${file%.md}"/*.md; do
                    annexName=''${annex#text/}
                    annexTitle=''${annexName##*/}
                    printf -- '  - [%s](%s)\n' "''${annexTitle%.md}" "$annexName"
                  done
                done
              } >src/SUMMARY.md
              # The JavaScript files of mdbook-mermaid, which its install command writes next to the
              # book.toml it rewrites: a temporary one, which keeps that of the repository as it is.
              mermaid=$(mktemp -d)
              trap 'rm -rf "$mermaid"' EXIT
              touch "$mermaid/book.toml"
              RUST_LOG=warn mdbook-mermaid install "$mermaid"
              cp "$mermaid"/*.js .
              install -m 644 ${mermaidJs} mermaid.min.js
              # mdbook-katex only warns of a formula that KaTeX refuses, whose source it keeps in
              # the page: the build fails on that warning, which tells the formula and its error.
              mdbook build 2>&1 | tee "$mermaid/build.log"
              if grep -q 'keeping the original content' "$mermaid/build.log"; then
                echo 'A formula does not render: see the warning of mdbook-katex above.' >&2
                exit 1
              fi
            '';
          };
        in
        {
          devkit.commands.build-site = {
            command = buildSite;
            description = "Build the site that GitHub Pages serves into book/";
          };

          devkit.checks = {
            # Checks that an annex of an RFC, a file of the directory named after it whose name
            # starts with its number, links only to itself and to the annexes before it, which it
            # builds on, and not to the main document of its RFC.
            # It reads the targets of the inline links, ](target), and of the definitions of the
            # reference links, [label]: target, on any line; a target is resolved from the
            # directory of the annex, after its anchor, ./ and ../<directory>/ are removed, and a
            # link to a later annex or to ../<directory>.md is reported with its file and its line.
            annexes.command = mkCommand {
              name = "check-annexes";
              packages = [ pkgs.gnugrep ];
              text = ''
                status=0
                while IFS= read -r -d "" file; do
                  directory=''${file%/*}
                  directory=''${directory##*/}
                  name=''${file##*/}
                  number=''${name%%-*}
                  while IFS=: read -r line target; do
                    target=''${target%%#*}
                    target=''${target#<}
                    target=''${target%>}
                    target=''${target#./}
                    target=''${target#"../$directory/"}
                    if [ "$target" = "../$directory.md" ]; then
                      echo "$file:$line: links to the main document of its RFC" >&2
                      status=1
                    elif [[ $target =~ ^[0-9]{2}-[^/]*\.md$ ]] &&
                      ((10#''${target%%-*} > 10#$number)); then
                      echo "$file:$line: links to the later annex $target" >&2
                      status=1
                    fi
                  done < <(grep -noP '\]\(\K[^)\s]+|^\s*\[[^\]]+\]:\s*\K\S+' "$file" || true)
                done < <(git ls-files -z ':(glob)text/*/[0-9][0-9]-*.md')
                if [ "$status" -ne 0 ]; then
                  echo 'An annex builds only on the annexes before it:' \
                    'reword the link above without it,' \
                    'or move the statement to the later annex.' >&2
                fi
                exit "$status"
              '';
            };
            flake.command = "nix flake check --quiet";
            # Checks that no link of the RFCs ends its text with a formula, which GitHub does not
            # render.
            links.command = mkCommand {
              name = "check-links";
              packages = [ pkgs.gnugrep ];
              text = ''
                mapfile -d "" files < <(git ls-files -z 'text/*.md')
                if [ ''${#files[@]} -eq 0 ]; then
                  exit 0
                fi
                if grep -nF '`$](' "''${files[@]}"; then
                  echo 'A link must not end its text with a formula: put the link on words,' \
                    "as \$\`x\`\$ of the [section](#section)." >&2
                  exit 1
                fi
              '';
            };
            markdownlint = {
              command = "markdownlint-cli2 '**/*.md'";
              packages = [ pkgs.markdownlint-cli2 ];
            };
            # Checks that a formula is named in its last column and a rule after its fraction, as
            # the names are extracted, and that every name designates one formula or rule of the
            # RFCs.
            names.command = mkCommand {
              name = "check-names";
              packages = [ pkgs.gnugrep ];
              text = ''
                mapfile -d "" files < <(git ls-files -z 'text/*.md')
                if [ ''${#files[@]} -eq 0 ]; then
                  exit 0
                fi
                # A name, then the end of its line, which may break the formula with \\, or with a
                # space as \\[1em] after a formula and \\[2em] after a rule.
                name='\([^()]*\)(?=\s*(\\\\(\[[12]em\])?)?\s*$)'
                status=0
                if grep -nP '&&' "''${files[@]}" | grep -vP "&&$name"; then
                  echo 'A column && of a formula must end its line with the name of the formula,' \
                    'as &&(\mathsf{op}_p).' >&2
                  status=1
                fi
                if grep -nP '^\s*\\frac' "''${files[@]}" | grep -vP "\\\;$name"; then
                  printf '%s %s\n' 'A rule must end its line with its name after its fraction,' \
                    'as \frac{…}{…}\;(\mathsf{def}).' >&2
                  status=1
                fi
                duplicates=$(
                  { grep -hoP "(&&|\\\;)\K$name" "''${files[@]}" || true; } | sort | uniq -d
                )
                if [ -n "$duplicates" ]; then
                  printf '%s\n' "$duplicates"
                  echo 'Each of these names designates several formulas or rules:' \
                    'give each its own name.' >&2
                  status=1
                fi
                exit "$status"
              '';
            };
            site.command = buildSite;
            taplo = {
              command = "taplo fmt --check";
              packages = [ pkgs.taplo ];
            };
            typos = {
              command = "typos";
              packages = [ pkgs.typos ];
            };
          };

          devkit.setups.vscode = {
            description = "Write the recommended VS Code configuration to .vscode/";
            command = mkSetup {
              name = "setup-vscode";
              mode = "644";
              files = {
                # One extension per tool of the checks, and the one that reviews the pull requests
                # in the editor.
                ".vscode/extensions.json" = json.generate "extensions.json" {
                  recommendations = [
                    "davidanson.vscode-markdownlint"
                    "editorconfig.editorconfig"
                    "github.vscode-github-actions"
                    "github.vscode-pull-request-github"
                    "jnoortheen.nix-ide"
                    "mkhl.direnv"
                    "mkhl.shfmt"
                    "redhat.vscode-yaml"
                    "tamasfe.even-better-toml"
                    "tekumara.typos-vscode"
                    "timonwong.shellcheck"
                  ];
                };
                ".vscode/settings.json" = json.generate "settings.json" {
                  # Lines are not wrapped at a fixed length.
                  "[markdown]"."editor.wordWrap" = "on";
                  # The binaries of the development shell, loaded by direnv, instead of the bundled
                  # ones.
                  "evenBetterToml.taplo.bundled" = false;
                  "shellcheck.executablePath" = "shellcheck";
                  # The nixd language server, which then formats with nixfmt instead of
                  # nix.formatterPath.
                  "nix.enableLanguageServer" = true;
                  "nix.serverPath" = "nixd";
                  "nix.serverSettings".nixd.formatting.command = [ "nixfmt" ];
                };
              };
            };
          };

          devkit.shell.packages = [ pkgs.nixd ];

          # Every command, which the flake check builds, and so lints, even those that no check
          # runs.
          checks = lib.mapAttrs (_: command: command.command.run) config.devkit.commands;
        };
    };
}
