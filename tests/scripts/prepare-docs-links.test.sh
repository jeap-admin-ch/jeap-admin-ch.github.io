#!/usr/bin/env bash
#
# Link rewriting in scripts/prepare-docs.sh.
#
# These rules are the fragile part of the pipeline: a handful of sed/perl
# expressions that must rewrite exactly the links which would break the
# Docusaurus build (onBrokenLinks: 'throw') and leave every other link alone.
# Both directions are asserted — rewritten shapes AND the near-misses that must
# survive untouched, since over-eager matching is the failure mode that reaches
# production silently.
#
# The tests run the real script, so they fail if a rule changes behaviour.
#
set -uo pipefail
. "$(dirname "${BASH_SOURCE[0]}")/lib/harness.sh"

# A repo section as clone-docs.sh assembles it: index.md from the repo README,
# the repo's docs/ flattened alongside it, docs/index.md demoted to modules.md.
fixture_section() {  # <repo>  (index.md body on stdin)
  local repo="$1"
  repo_section "$repo"
  doc "$repo/policy.md"      <<<'# Policy'
  doc "$repo/modules.md"     <<<'# Modules'
  doc "$repo/a-b_c.1.md"     <<<'# Odd name'
  doc "$repo/sub/dir/page.md" <<<'# Nested page'
  doc "$repo/images/x.png"   <<<'not really a png'
}

# ---------------------------------------------------------------------------
# Rule 2b — README links into the repo's own docs/, which is flattened into the
# section during assembly.
# ---------------------------------------------------------------------------
test_readme_docs_links_are_rewritten_to_sibling_pages() {
  fixture_section demo <<'MD'
# Demo

- [plain](docs/policy.md)
- [dotslash](./docs/policy.md)
- [nested](docs/sub/dir/page.md)
- [dotted](docs/a-b_c.1.md)
- [demoted-index](docs/index.md)
- [image](docs/images/x.png)
MD

  run_prepare

  local index; index="$(section_dir demo)/index.md"
  assert_link "$index" plain         './policy.md'
  assert_link "$index" dotslash      './policy.md'
  assert_link "$index" nested        './sub/dir/page.md'
  assert_link "$index" dotted        './a-b_c.1.md'
  assert_link "$index" demoted-index './modules.md'
  assert_link "$index" image         'images/x.png'
  assert_not_contains "$index" '](docs/' 'no docs/ prefix may survive'
}

# The regression this suite exists for: a README deep-linking into its own docs
# used to leave the link unrewritten, which failed the build (JEAP-7398).
test_fragments_are_carried_across_the_rewrite() {
  fixture_section demo <<'MD'
# Demo

- [anchored](docs/policy.md#incomplete-scans)
- [nested-anchored](docs/sub/dir/page.md#frag)
- [dotted-anchored](docs/a-b_c.1.md#a-b)
- [index-anchored](docs/index.md#top)
- [dotslash-anchored](./docs/policy.md#incomplete-scans)
MD

  run_prepare

  local index; index="$(section_dir demo)/index.md"
  assert_link "$index" anchored          './policy.md#incomplete-scans'
  assert_link "$index" nested-anchored    './sub/dir/page.md#frag'
  assert_link "$index" dotted-anchored    './a-b_c.1.md#a-b'
  assert_link "$index" index-anchored     './modules.md#top'
  assert_link "$index" dotslash-anchored  './policy.md#incomplete-scans'
}

# The over-matching guard: a URL that merely CONTAINS /docs/ must not be touched.
test_absolute_urls_containing_docs_are_left_alone() {
  fixture_section demo <<'MD'
# Demo

- [external](https://example.org/docs/policy.md)
- [external-anchored](https://example.org/docs/policy.md#x)
- [external-index](https://example.org/docs/index.md)
- [protocol-relative](//example.org/docs/policy.md)
MD

  run_prepare

  local index; index="$(section_dir demo)/index.md"
  assert_link "$index" external           'https://example.org/docs/policy.md'
  assert_link "$index" external-anchored  'https://example.org/docs/policy.md#x'
  assert_link "$index" external-index     'https://example.org/docs/index.md'
  assert_link "$index" protocol-relative  '//example.org/docs/policy.md'
}

# ---------------------------------------------------------------------------
# Rule 2a-bis — links to source-repo files that are NOT published as doc pages
# become links to the file on GitHub, with the path resolved back to its
# location in the source repo.
# ---------------------------------------------------------------------------
test_readme_links_to_unpublished_repo_files_point_at_github() {
  local gh='https://github.com/jeap-admin-ch/demo/blob/main'
  fixture_section demo <<'MD'
# Demo

- [script](scripts/build.sh)
- [sibling](CONTRIBUTING.md)
- [folder](src/main)
- [anchored](scripts/build.sh#L3)
MD

  run_prepare

  local index; index="$(section_dir demo)/index.md"
  assert_link "$index" script   "$gh/scripts/build.sh"
  assert_link "$index" sibling  "$gh/CONTRIBUTING.md"
  assert_link "$index" folder   "$gh/src/main"
  assert_link "$index" anchored "$gh/scripts/build.sh#L3"
}

# A subpage came from the repo's docs/, so its relative links resolve against
# docs/ — `../x` escapes to the repo root and has no doc page.
test_subpage_links_escaping_docs_point_at_github() {
  repo_section demo <<<'# Demo'
  doc demo/other.md <<<'# Other'
  doc demo/guide.md <<'MD'
# Guide

- [escape](../pom.xml)
- [escape-anchored](../pom.xml#L10)
- [deep-escape](../../elsewhere/file.txt)
- [peer](other.md)
- [peer-anchored](other.md#heading)
MD

  run_prepare

  local guide; guide="$(section_dir demo)/guide.md"
  assert_link "$guide" escape          'https://github.com/jeap-admin-ch/demo/blob/main/pom.xml'
  assert_link "$guide" escape-anchored 'https://github.com/jeap-admin-ch/demo/blob/main/pom.xml#L10'
  assert_link "$guide" peer            'other.md'
  assert_link "$guide" peer-anchored   'other.md#heading'
  # Escaping above the repo root cannot be expressed as a repo file link.
  assert_link "$guide" deep-escape     '../../elsewhere/file.txt'
}

test_non_relative_links_are_never_turned_into_repo_links() {
  repo_section demo <<'MD'
# Demo

- [https](https://example.org/x)
- [mail](mailto:jeap@example.org)
- [site-root](/docs/other-repo/page)
- [anchor](#section)
MD

  run_prepare

  local index; index="$(section_dir demo)/index.md"
  assert_link "$index" https     'https://example.org/x'
  assert_link "$index" mail      'mailto:jeap@example.org'
  assert_link "$index" site-root '/docs/other-repo/page'
  assert_link "$index" anchor    '#section'
}

test_repo_web_base_url_is_configurable() {
  repo_section demo <<'MD'
# Demo

- [script](scripts/build.sh)
MD

  run_prepare REPO_WEB_BASE_URL=https://git.example.org/team

  assert_link "$(section_dir demo)/index.md" script \
    'https://git.example.org/team/demo/blob/main/scripts/build.sh'
}

# ---------------------------------------------------------------------------
# Rule 3 — applied tree-wide, including the curated umbrella content at the top
# level (which the repo-section transforms never touch).
# ---------------------------------------------------------------------------
test_parent_readme_links_point_at_the_umbrella_repo() {
  doc using-jeap.md <<'MD'
# Using jEAP

- [up-one](../README.md)
- [up-two](../../README.md)
- [other-parent-file](../CHANGELOG.md)
- [own-readme](README.md)
MD

  run_prepare

  local page; page="$(docs_dest)/using-jeap.md"
  assert_link "$page" up-one 'https://github.com/jeap-admin-ch/jeap#readme'
  assert_link "$page" up-two 'https://github.com/jeap-admin-ch/jeap#readme'
  # Only ../README.md is redirected; other parent links are the source's business.
  assert_link "$page" other-parent-file '../CHANGELOG.md'
  assert_link "$page" own-readme        'README.md'
}

test_absolute_site_urls_are_folded_to_internal_links() {
  doc using-jeap.md <<'MD'
# Using jEAP

- [internal](https://jeap-admin-ch.github.io/jeap-messaging/x)
- [internal-root](https://jeap-admin-ch.github.io/)
- [foreign](https://jeap-admin-ch.github.com/jeap-messaging/x)
- [other-host](https://example.github.io/jeap-messaging/x)
MD

  run_prepare

  local page; page="$(docs_dest)/using-jeap.md"
  assert_link "$page" internal      '/jeap-messaging/x'
  assert_link "$page" internal-root '/'
  # The '.' in the site URL is escaped, so a look-alike host must not match.
  assert_link "$page" foreign    'https://jeap-admin-ch.github.com/jeap-messaging/x'
  assert_link "$page" other-host 'https://example.github.io/jeap-messaging/x'
}

test_umbrella_and_site_urls_are_configurable() {
  doc using-jeap.md <<'MD'
# Using jEAP

- [up](../README.md)
- [internal](https://docs.example.org/section/page)
MD

  run_prepare UMBRELLA_REPO_URL=https://git.example.org/team/umbrella \
              SITE_BASE_URL=https://docs.example.org

  local page; page="$(docs_dest)/using-jeap.md"
  assert_link "$page" up       'https://git.example.org/team/umbrella#readme'
  assert_link "$page" internal '/section/page'
}

# ---------------------------------------------------------------------------
# Rule 2a — the boilerplate sections of the README landing page are removed:
# their ./CHANGELOG.md and ./LICENSE links have no doc page. Only those
# sections go, the rest of the page stays.
# ---------------------------------------------------------------------------
test_readme_boilerplate_sections_are_removed() {
  local heading
  for heading in 'Changelog' 'Change Log' 'Changes' 'Change' 'Note' 'Notes' 'License' 'Licence' 'Notes on releases'; do
    rm -rf "$DOCS_DEST"; mkdir -p "$DOCS_DEST"
    repo_section demo <<MD
# Demo

Kept content.

## $heading

- [changelog](./CHANGELOG.md)
MD
    run_prepare
    local index; index="$(section_dir demo)/index.md"
    assert_contains "$index" 'Kept content.' "content above '## $heading' must survive"
    assert_not_contains "$index" "## $heading" "'## $heading' must be removed"
    assert_not_contains "$index" 'CHANGELOG.md' "links below '## $heading' must be gone"
  done
}

test_removal_only_matches_second_level_headings() {
  repo_section demo <<'MD'
# Demo

## Licensing model

Kept: this is a real section, not the boilerplate.

### License

Kept: deeper heading.

## Getting started with Changes

Kept: heading does not start with the boilerplate word.
MD

  run_prepare

  local index; index="$(section_dir demo)/index.md"
  assert_contains "$index" '## Licensing model' 'a longer word must not match'
  assert_contains "$index" '### License'        'only ## headings are boilerplate'
  assert_contains "$index" '## Getting started with Changes' 'the word must lead the heading'
}

test_content_after_a_boilerplate_section_is_kept() {
  repo_section demo <<'MD'
# Demo

Intro.

## Changes

See [CHANGELOG.md](./CHANGELOG.md).

## Prerequisites

Java and Docker.

## Getting started

Start it.

### Profiles

Kept: a subsection of a kept section.

## Note

Part of [jEAP](https://github.com/jeap-admin-ch/jeap).

## Attributions

Kept: a section after the trailing boilerplate.

## License

[Apache License 2.0](./LICENSE)
MD

  run_prepare

  local index; index="$(section_dir demo)/index.md"
  assert_contains     "$index" 'Intro.'                  'content above the first boilerplate section must stay'
  assert_contains     "$index" '## Prerequisites'        'a section after ## Changes must stay'
  assert_contains     "$index" '## Getting started'      'a section after ## Changes must stay'
  assert_contains     "$index" 'Kept: a subsection'      'a subsection of a kept section must stay'
  assert_contains     "$index" '## Attributions'         'a section between ## Note and ## License must stay'
  assert_not_contains "$index" '## Changes'              '## Changes must be removed'
  assert_not_contains "$index" '## Note'                 '## Note must be removed'
  assert_not_contains "$index" '## License'              '## License must be removed'
  assert_not_contains "$index" 'CHANGELOG.md'            'the body of ## Changes must be removed'
  assert_not_contains "$index" 'jeap-admin-ch/jeap'      'the body of ## Note must be removed'
  assert_not_contains "$index" 'LICENSE'                 'the body of ## License must be removed'
}

test_a_boilerplate_section_ends_at_the_next_heading_of_level_one_or_two() {
  repo_section demo <<'MD'
# Demo

## License

Removed.

### Third-party licenses

Removed: a subsection of a removed section.

# Appendix

Kept: a level-1 heading ends the section.
MD

  run_prepare

  local index; index="$(section_dir demo)/index.md"
  assert_not_contains "$index" 'Removed'                 'a subsection of a boilerplate section goes with it'
  assert_contains     "$index" '# Appendix'              'a level-1 heading ends the boilerplate section'
  assert_contains     "$index" 'Kept: a level-1 heading' 'the content after it must stay'
}

test_lines_in_fenced_code_blocks_are_not_headings() {
  repo_section demo <<'MD'
# Demo

## Getting started

```bash
## Note: kept, a comment in a shell snippet
./mvnw install
```

Kept: after the first fence.

## Changes

~~~~
## Usage
~~~
Removed: a shorter run of the fence character does not close the fence.
~~~~

Removed: still part of ## Changes.

## Usage

Kept.
MD

  run_prepare

  local index; index="$(section_dir demo)/index.md"
  assert_contains     "$index" '## Note: kept'           'a heading-like line in a code block must not start a section'
  assert_contains     "$index" './mvnw install'          'the code block must stay whole'
  assert_contains     "$index" 'Kept: after the first fence.'
  assert_not_contains "$index" 'Removed'                 'a heading-like line in a code block must not end a section'
  assert_contains     "$index" 'Kept.'                   'the next real heading ends the section'
}

test_boilerplate_sections_are_removed_from_jme_example_pages() {
  repo_section jme-examples/jme-widget-example <<'MD'
# JME Widget Example

## Changes

See [CHANGELOG.md](./CHANGELOG.md).

## Getting started

Kept.

## License

[Apache License 2.0](./LICENSE)
MD

  run_prepare

  local index; index="$(section_dir jme-examples/jme-widget-example)/index.md"
  assert_contains     "$index" '## Getting started'      'a section after ## Changes must stay on a JME page'
  assert_not_contains "$index" '## Changes'              '## Changes must be removed from a JME page'
  assert_not_contains "$index" '## License'              '## License must be removed from a JME page'
}

run_tests
