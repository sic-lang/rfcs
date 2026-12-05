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
          inherit (config.devkit.formats) json yaml;
          title = "The Sic RFC Book";
          mathjax = "${pkgs.mathjax}/lib/node_modules/mathjax";
          # The font of MathJax, which MathJax loads in the browser from the path of its fonts.
          mathjaxFont = pkgs.fetchzip {
            url =
              "https://registry.npmjs.org/@mathjax/mathjax-newcm-font/-/"
              + "mathjax-newcm-font-${pkgs.mathjax.version}.tgz";
            hash = "sha256-vASoRPehVk4WV4OHr15E6CtWkPHYDM1Vsa5rmoLnQsg=";
          };
          mermaid = pkgs.fetchurl {
            url = "https://cdn.jsdelivr.net/npm/mermaid@12.2.0/dist/mermaid.min.js";
            hash = "sha256-qKam+AWwdKgmGiglyG+ZyAVKyzs19Qu34kpPnyw8O58=";
          };
          # The files that the book adds to the default UI of Antora.
          supplementalUi = pkgs.symlinkJoin {
            name = "supplemental-ui";
            paths = [
              ./site/supplemental-ui
              # The entries of MathJax but the link es5 to its own directory, a cycle that Antora
              # refuses.
              (pkgs.runCommand "vendor" { } ''
                mkdir -p "$out/js/vendor/mathjax"
                for entry in ${mathjax}/*; do
                  if [ "$entry" != ${mathjax}/es5 ]; then
                    ln -s "$entry" "$out/js/vendor/mathjax/"
                  fi
                done
                # The parts of the font that the output CHTML of MathJax loads.
                mkdir "$out/js/vendor/mathjax-newcm-font"
                ln -s ${mathjaxFont}/{chtml,chtml.js} "$out/js/vendor/mathjax-newcm-font/"
                ln -s ${mermaid} "$out/js/vendor/mermaid.min.js"
              '')
            ];
          };
          # The component of the book, which holds every page, at the root of the site.
          component = yaml.generate "antora.yml" {
            name = "ROOT";
            version = null;
            inherit title;
            nav = [ "modules/ROOT/nav.adoc" ];
          };
          playbook = yaml.generate "antora-playbook.yml" {
            site = {
              inherit title;
              url = "https://sic-lang.github.io/rfcs";
            };
            content.sources = [
              {
                url = "./";
                edit_url = false;
              }
            ];
            ui = {
              bundle.url = "${pkgs.antora-ui-default}/ui-bundle.zip";
              supplemental_files = "${supplementalUi}";
            };
            asciidoc = {
              # The identifiers that GitHub gives to the sections of an AsciiDoc file, so that a
              # link to a section is the same on GitHub and in the book, and LaTeX as the notation
              # of every formula.
              attributes = {
                idprefix = "";
                idseparator = "-";
                stem = "latexmath";
              };
              extensions = [ "${./site/extensions/mermaid.js}" ];
            };
            antora.extensions = [
              {
                require = "${./site/extensions/check-formulas.js}";
                inherit mathjax;
                configuration = "${./site/supplemental-ui/js/mathjax-config.js}";
              }
              "${pkgs.antora-lunr-extension}"
            ];
            runtime = {
              cache_dir = "./cache";
              # Fails the build on any warning, of Asciidoctor, of Antora or of the check of the
              # formulas.
              log = {
                failure_level = "warn";
                format = "pretty";
              };
            };
          };
          # Builds the RFC book into book/ with Antora, from a component that the command writes in
          # a temporary Git repository, as Antora requires: its pages link every entry of text/,
          # and its start page is the README, converted by pandoc.
          # The navigation lists the RFCs in the order of their file names, that is of their
          # numbers, which never change: an accepted RFC is never renumbered.
          # The annexes of an RFC, in the directory named after it, are listed under it, in the
          # order of their file names, which start with their numbers.
          buildSite = mkCommand {
            name = "build-site";
            packages = [
              pkgs.antora
              pkgs.gitMinimal
              pkgs.gnused
              pkgs.pandoc
            ];
            text = ''
              source=$(mktemp -d)
              trap 'rm -rf "$source"' EXIT
              pages=$source/modules/ROOT/pages
              mkdir -p "$pages"
              for entry in text/*; do
                ln -s "$PWD/$entry" "$pages/''${entry#text/}"
              done
              pandoc --from gfm --to asciidoc --standalone --wrap preserve \
                --shift-heading-level-by -1 --output "$pages/index.adoc" README.md
              # An RFC without annexes has no directory, whose pattern then matches nothing.
              shopt -s nullglob
              {
                for file in text/*.adoc; do
                  printf '* xref:%s[]\n' "''${file#text/}"
                  for annex in "''${file%.adoc}"/*.adoc; do
                    printf '** xref:%s[]\n' "''${annex#text/}"
                  done
                done
              } >"$source/modules/ROOT/nav.adoc"
              cp ${component} "$source/antora.yml"
              cp ${playbook} "$source/antora-playbook.yml"
              # Antora reads the files of a local repository from its worktree, once it has a
              # commit.
              export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
              git -C "$source" init --quiet
              git -C "$source" -c user.name=build-site -c user.email= commit --quiet --allow-empty \
                --message Book
              rm -rf book
              # The messages name each page by the file of the repository from which it comes.
              antora --to-dir book "$source/antora-playbook.yml" 2>&1 |
                sed -e "s|$pages/index.adoc|README.md|" -e "s|$pages/|text/|"
              # The licenses, which the README links.
              cp -r LICENSES book/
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
            # It reads the targets of the cross references, xref:target[…] and <<target,…>>, on any
            # line, and resolves each as Antora resolves the page of a cross reference: after its
            # anchor and the prefix of its resource ID are removed, from the directory of the annex
            # when it starts with ./, and from text/ otherwise, each .. removing the segment before
            # it; a link to a later annex or to the main document is reported with its file and
            # its line.
            annexes.command = mkCommand {
              name = "check-annexes";
              packages = [ pkgs.gnugrep ];
              text = ''
                status=0
                while IFS= read -r -d "" file; do
                  directory=''${file#text/}
                  directory=''${directory%/*}
                  name=''${file##*/}
                  number=''${name%%-*}
                  while IFS=: read -r line target; do
                    target=''${target%%#*}
                    target=''${target##*[:$]}
                    if [[ $target == ./* ]]; then
                      target=$directory/''${target#./}
                    fi
                    segments=()
                    IFS=/ read -ra parts <<<"$target"
                    for part in "''${parts[@]}"; do
                      case $part in
                      ..)
                        if [ ''${#segments[@]} -gt 0 ]; then
                          unset 'segments[-1]'
                        fi
                        ;;
                      . | "") ;;
                      *) segments+=("$part") ;;
                      esac
                    done
                    page=$(IFS=/ && echo "''${segments[*]}")
                    if [ "$page" = "$directory.adoc" ]; then
                      echo "$file:$line: links to the main document of its RFC" >&2
                      status=1
                    elif [[ $page =~ ^"$directory"/([0-9]{2})-[^/]*\.adoc$ ]] &&
                      ((10#''${BASH_REMATCH[1]} > 10#$number)); then
                      echo "$file:$line: links to the later annex ''${page#"$directory/"}" >&2
                      status=1
                    fi
                  done < <(grep -noP 'xref:\K[^\s\[]+(?=\[)|<<\K[^\s,>]+(?=[,>])' "$file" || true)
                done < <(git ls-files -z ':(glob)text/*/[0-9][0-9]-*.adoc')
                if [ "$status" -ne 0 ]; then
                  echo 'An annex builds only on the annexes before it:' \
                    'reword the link above without it,' \
                    'or move the statement to the later annex.' >&2
                fi
                exit "$status"
              '';
            };
            flake.command = "nix flake check --quiet";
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
                mapfile -d "" files < <(git ls-files -z 'text/*.adoc')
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
            # Checks that each part of a block of math between the spaces \\[1em] and \\[2em] that
            # end its lines holds at most one name, and ends with \\[1em] after a formula and with
            # \\[2em] after a rule, since the names are related to their formulas by these parts.
            # A name is recognized as the check names does, once the space or the line break \\
            # that ends its line is removed: after && for a formula, and after \; for a rule.
            spacing.command = mkCommand {
              name = "check-spacing";
              packages = [ pkgs.gawk ];
              text = ''
                mapfile -d "" files < <(git ls-files -z 'text/*.adoc')
                if [ ''${#files[@]} -eq 0 ]; then
                  exit 0
                fi
                awk '
                  function report(line, message) {
                    printf "%s:%d: %s\n", FILENAME, line, message > "/dev/stderr"
                    status = 1
                  }
                  function endPart(space) {
                    if (formulas + rules > 1) {
                      report(several, "this name shares its part with the name before it")
                    }
                    if (rules > 0 && space == "1em") {
                      report(FNR, "a rule ends with \\\\[1em]")
                    }
                    if (formulas > 0 && space == "2em") {
                      report(FNR, "a formula ends with \\\\[2em]")
                    }
                    formulas = rules = 0
                  }
                  FNR == 1 { math = 0; style = "" }
                  math && $0 == "++++" {
                    endPart("")
                    math = 0
                    next
                  }
                  !math {
                    math = style == "[latexmath]" && $0 == "++++"
                    style = $0
                    next
                  }
                  math {
                    line = $0
                    sub(/[[:space:]]+$/, "", line)
                    space = ""
                    if (match(line, /\\\\\[[12]em\]$/)) {
                      space = substr(line, RSTART + 3, 3)
                      line = substr(line, 1, RSTART - 1)
                    } else {
                      sub(/\\\\$/, "", line)
                    }
                    sub(/[[:space:]]+$/, "", line)
                    names = formulas + rules
                    if (line ~ /&&\([^()]*\)$/) {
                      formulas++
                    } else if (line ~ /\\;\([^()]*\)$/) {
                      rules++
                    }
                    if (names == 1 && formulas + rules == 2) {
                      several = FNR
                    }
                    if (space != "") {
                      endPart(space)
                    }
                  }
                  END {
                    if (status) {
                      print "End each formula with \\\\[1em] and each rule with \\\\[2em]" \
                        " when another follows it in its block of math, so that each part" \
                        " between these spaces holds one name." > "/dev/stderr"
                    }
                    exit status
                  }
                ' "''${files[@]}"
              '';
            };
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
                    "asciidoctor.asciidoctor-vscode"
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
                  "[asciidoc]"."editor.wordWrap" = "on";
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

          # AsciiDoc puts one sentence on each line.
          devkit.editorconfig.settings.sections."*.adoc".max_line_length = "unset";

          devkit.shell.packages = [ pkgs.nixd ];

          # Every command, which the flake check builds, and so lints, even those that no check
          # runs.
          checks = lib.mapAttrs (_: command: command.command.run) config.devkit.commands;
        };
    };
}
