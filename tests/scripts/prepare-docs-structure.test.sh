#!/usr/bin/env bash
#
# Sidebar structure produced by scripts/prepare-docs.sh: the _order manifest
# (at the root and nested in any folder), the _categories routing manifest, the
# getting-started pin, and idempotency.
#
# The ordering lives in manifests shipped by the umbrella repo, so the site
# build is the only thing that reads them — a malformed entry or an off-by-one
# position is invisible until the sidebar renders wrong. These tests assert the
# metadata the script writes, straight from fixture manifests.
#
set -uo pipefail
. "$(dirname "${BASH_SOURCE[0]}")/lib/harness.sh"

# The curated umbrella content: an _order manifest plus the pages it names.
umbrella_fixture() {
  doc _order <<'MD'
# A comment line, ignored.

what-is-jeap
using-jeap
building-blocks | App Building Blocks
MD
  doc what-is-jeap.md  <<<'# What is jEAP'
  doc using-jeap.md    <<<'# Using jEAP'
  doc building-blocks/index.md <<<'# App Building Blocks'
}

# ---------------------------------------------------------------------------
# _order — the umbrella's top-level sidebar manifest
# ---------------------------------------------------------------------------
test_order_manifest_positions_files_and_folders() {
  umbrella_fixture
  run_prepare

  assert_contains "$(docs_dest)/what-is-jeap.md" 'sidebar_position: 1' 'first entry'
  assert_contains "$(docs_dest)/using-jeap.md"   'sidebar_position: 2' 'second entry'

  local cat; cat="$(docs_dest)/building-blocks/_category_.json"
  assert_json_field "$cat" label    'App Building Blocks'
  assert_json_field "$cat" position 3
  # Top-level categories start collapsed too, so the sidebar opens as a short
  # list of chapters rather than the whole tree.
  assert_json_field "$cat" collapsed true
}

test_order_manifest_ignores_comments_blanks_and_md_suffix() {
  doc _order <<'MD'
# leading comment

  what-is-jeap
using-jeap.md      # trailing comment

MD
  doc what-is-jeap.md <<<'# What is jEAP'
  doc using-jeap.md   <<<'# Using jEAP'

  run_prepare

  # Comment-only and blank lines must not consume a position.
  assert_contains "$(docs_dest)/what-is-jeap.md" 'sidebar_position: 1' 'surrounding whitespace trimmed'
  assert_contains "$(docs_dest)/using-jeap.md"   'sidebar_position: 2' 'a .md suffix is tolerated'
}

test_order_manifest_derives_a_folder_label_when_none_is_given() {
  doc _order <<<'app_building-blocks'
  doc app_building-blocks/index.md <<<'# Section'

  run_prepare

  assert_json_field "$(docs_dest)/app_building-blocks/_category_.json" label 'App Building Blocks'
}

test_source_front_matter_wins_over_the_order_manifest() {
  doc _order <<<'what-is-jeap'
  doc what-is-jeap.md <<'MD'
---
sidebar_position: 42
title: Kept
---

# What is jEAP
MD

  run_prepare

  local page; page="$(docs_dest)/what-is-jeap.md"
  assert_contains "$page" 'sidebar_position: 42' 'source front matter must be left alone'
  assert_not_contains "$page" 'sidebar_position: 1'
}

test_a_missing_manifest_entry_warns_instead_of_failing() {
  doc _order <<'MD'
what-is-jeap
does-not-exist
MD
  doc what-is-jeap.md <<<'# What is jEAP'

  run_prepare

  assert_output "manifest entry 'does-not-exist' not found"
  assert_contains "$(docs_dest)/what-is-jeap.md" 'sidebar_position: 1' 'other entries still applied'
}

test_a_missing_manifest_warns_and_leaves_the_tree_alone() {
  doc what-is-jeap.md <<<'# What is jEAP'

  run_prepare

  assert_output 'no manifest at'
  assert_not_contains "$(docs_dest)/what-is-jeap.md" 'sidebar_position'
}

test_manifest_folders_are_not_treated_as_repo_sections() {
  doc _order <<<'using-jeap'
  doc using-jeap/index.md <<'MD'
# Using jEAP

## License

Curated content keeps its own License section.
MD

  run_prepare

  local index; index="$(docs_dest)/using-jeap/index.md"
  assert_contains "$index" '## License' 'curated sections must not get the README truncation'
  assert_json_field "$(docs_dest)/using-jeap/_category_.json" label 'Using Jeap'
}

# ---------------------------------------------------------------------------
# Nested _order — a folder below the root orders its own children
# ---------------------------------------------------------------------------
# A curated topic folder as the umbrella ships it: an index page, pages and
# subfolders listed in reading order by the folder's own manifest.
nested_fixture() {
  doc _order <<'MD'
what-is-jeap
concepts | Concepts
MD
  doc what-is-jeap.md  <<<'# What is jEAP'
  doc concepts/index.md <<<'# Concepts'
  doc concepts/security/index.md <<<'# Security'
  doc concepts/security/_order <<'MD'
oidc                     # a page
role-concept.md          # a page, .md suffix tolerated
protecting | Protecting REST APIs
testing
MD
  doc concepts/security/oidc.md          <<<'# OIDC'
  doc concepts/security/role-concept.md  <<<'# Role concept'
  doc concepts/security/protecting/index.md <<<'# Protecting'
  doc concepts/security/testing/index.md    <<<'# Testing'
}

test_a_nested_manifest_positions_the_folders_own_children() {
  nested_fixture
  run_prepare

  local sec; sec="$(docs_dest)/concepts/security"
  assert_contains "$sec/oidc.md"         'sidebar_position: 1'
  assert_contains "$sec/role-concept.md" 'sidebar_position: 2'
  assert_json_field "$sec/protecting/_category_.json" position 3
  assert_json_field "$sec/testing/_category_.json"    position 4
  # Only the manifest's own children are touched: the manifest folder itself gets
  # no metadata (its parent has no manifest), and the root manifest's metadata
  # for the parent survives.
  assert_no_file "$sec/_category_.json" 'the manifest folder itself is not positioned'
  assert_json_field "$(docs_dest)/concepts/_category_.json" label    'Concepts'
  assert_json_field "$(docs_dest)/concepts/_category_.json" position 2
  assert_not_contains "$(docs_dest)/concepts/index.md" 'Source on GitHub' 'a curated folder is not a repo section'
}

test_a_nested_category_is_collapsed_and_labelled_only_when_asked() {
  nested_fixture
  run_prepare

  local sec; sec="$(docs_dest)/concepts/security"
  assert_json_field "$sec/protecting/_category_.json" label     'Protecting REST APIs'
  assert_json_field "$sec/protecting/_category_.json" collapsed true
  # Without `| Label` no label is written, so Docusaurus takes the index.md title
  # (a derived "Testing" would be a lucky coincidence here; assert the key is absent).
  assert_not_contains "$sec/testing/_category_.json" '"label"' 'no label key without an explicit label'
  assert_json_field "$sec/testing/_category_.json" collapsed true
}

test_a_nested_manifest_entry_naming_a_path_is_rejected() {
  nested_fixture
  doc concepts/security/_order <<'MD'
protecting/index
../index
oidc
MD

  run_prepare

  assert_output "must name a direct child"
  # Rejected entries consume no position.
  assert_contains "$(docs_dest)/concepts/security/oidc.md" 'sidebar_position: 1'
  assert_no_file "$(docs_dest)/concepts/security/protecting/_category_.json"
}

test_a_missing_nested_manifest_entry_warns_instead_of_failing() {
  nested_fixture
  doc concepts/security/_order <<'MD'
does-not-exist
oidc
MD

  run_prepare

  assert_output "manifest entry 'does-not-exist' not found"
  assert_contains "$(docs_dest)/concepts/security/oidc.md" 'sidebar_position: 2' 'a missing entry keeps its slot'
}

test_source_front_matter_wins_over_a_nested_manifest() {
  nested_fixture
  doc concepts/security/oidc.md <<'MD'
---
sidebar_position: 42
---

# OIDC
MD

  run_prepare

  assert_contains     "$(docs_dest)/concepts/security/oidc.md" 'sidebar_position: 42'
  assert_not_contains "$(docs_dest)/concepts/security/oidc.md" 'sidebar_position: 1'
}

test_a_nested_manifest_inside_a_routed_repo_section_is_applied_at_its_final_location() {
  categories_fixture
  repo_section jeap-audit <<<'# Audit'
  doc jeap-audit/sub/_order <<'MD'
usage
reference
MD
  doc jeap-audit/sub/reference.md <<<'# Reference'
  doc jeap-audit/sub/usage.md     <<<'# Usage'

  run_prepare

  local sec; sec="$(docs_dest)/building-blocks/libraries/jeap-audit"
  assert_contains "$sec/sub/usage.md"     'sidebar_position: 1'
  assert_contains "$sec/sub/reference.md" 'sidebar_position: 2'
  # The section's own category (written by the repo-section step) is untouched.
  assert_json_field "$sec/_category_.json" label 'jeap-audit'
}

# The nested pass must run AFTER routing: a manifest in a subcategory folder can
# only find a routed repo section there once the section has been moved in.
test_a_nested_manifest_in_a_subcategory_orders_the_repo_sections_routed_into_it() {
  categories_fixture
  repo_section jeap-audit <<<'# Audit'
  repo_section jeap-zzz   <<<'# Another library'
  doc building-blocks/libraries/_order <<'MD'
jeap-zzz
jeap-audit
MD

  run_prepare

  local lib; lib="$(docs_dest)/building-blocks/libraries"
  assert_json_field "$lib/jeap-zzz/_category_.json"   position 1
  assert_json_field "$lib/jeap-audit/_category_.json" position 2
  # A listed section is relabelled from its README title (no label key written).
  assert_not_contains "$lib/jeap-audit/_category_.json" '"label"'
}

# Labels are free text from the manifest; the JSON must stay valid and decode
# back to the label for quotes, backslashes and control characters alike.
test_a_category_label_with_special_characters_stays_valid_json() {
  # A leading "-" must not be read as a Perl switch by the encoder.
  local tab=$'\t'
  doc _order <<<"section | -- Say \"hi\"${tab}\\ back"
  doc section/index.md <<<'# Section'

  run_prepare

  local cat decoded; cat="$(docs_dest)/section/_category_.json"
  decoded="$(node -e 'process.stdout.write(JSON.parse(require("fs").readFileSync(process.argv[1], "utf8")).label)' "$cat" 2>/dev/null)" ||
    fail "the _category_.json is not valid JSON:
$(sed 's/^/      /' "$cat")"
  assert_eq "-- Say \"hi\"${tab}\\ back" "$decoded" 'the label decodes back to the manifest text'
}

# ---------------------------------------------------------------------------
# Repo sections without a _categories manifest — flat, positions 100+
# ---------------------------------------------------------------------------
test_repo_sections_sort_after_the_curated_content() {
  umbrella_fixture
  repo_section zeta-repo  <<<'# Zeta'
  repo_section alpha-repo <<<'# Alpha'

  run_prepare

  # Alphabetical, stepping by 10, starting after the manifest positions.
  assert_json_field "$(section_dir alpha-repo)/_category_.json" position 100
  assert_json_field "$(section_dir zeta-repo)/_category_.json"  position 110
  assert_json_field "$(section_dir alpha-repo)/_category_.json" label 'alpha-repo'
  assert_json_field "$(section_dir alpha-repo)/_category_.json" collapsed true
}

test_repo_section_links_to_its_github_source() {
  umbrella_fixture
  repo_section alpha-repo <<<'# Alpha

Some content.'

  run_prepare REPO_WEB_BASE_URL="https://github.com/jeap-admin-ch"

  assert_link "$(section_dir alpha-repo)/index.md" 'Source on GitHub' \
    'https://github.com/jeap-admin-ch/alpha-repo'
}

test_a_folder_without_an_index_is_not_a_repo_section() {
  doc loose/page.md <<<'# Just a page'

  run_prepare

  assert_no_file "$(docs_dest)/loose/_category_.json" 'no index.md means no repo section'
}

# ---------------------------------------------------------------------------
# _categories — routing repo sections into App Building Blocks subcategories
# ---------------------------------------------------------------------------
categories_fixture() {
  umbrella_fixture
  doc _categories <<'MD'
# Subcategories, in sidebar order:
libraries              | Libraries
spring-boot-starters   | Spring Boot Starters
tooling                | Tooling & Registries

jeap-audit         = library
jeap-cli           = tool
jeap-explicit-name = spring-boot-starters
MD
}

test_categories_manifest_defines_subcategories_in_order() {
  categories_fixture
  run_prepare

  local bb; bb="$(docs_dest)/building-blocks"
  assert_json_field "$bb/libraries/_category_.json"            label    'Libraries'
  assert_json_field "$bb/libraries/_category_.json"            position 1
  assert_json_field "$bb/spring-boot-starters/_category_.json" position 2
  assert_json_field "$bb/tooling/_category_.json"              label    'Tooling & Registries'
  assert_json_field "$bb/tooling/_category_.json"              position 3
  # A declared subcategory with no folder gets a stub landing page.
  assert_file "$bb/tooling/index.md" 'declared subcategory needs a landing page'
}

test_routing_lines_move_repo_sections_into_their_subcategory() {
  categories_fixture
  repo_section jeap-audit <<<'# Audit'
  repo_section jeap-cli   <<<'# CLI'
  repo_section jeap-explicit-name <<<'# Explicit'

  run_prepare

  local bb; bb="$(docs_dest)/building-blocks"
  assert_dir "$bb/libraries/jeap-audit"                 'library alias routes to libraries'
  assert_dir "$bb/tooling/jeap-cli"                     'tool alias routes to tooling'
  assert_dir "$bb/spring-boot-starters/jeap-explicit-name" 'a folder name may be used directly'
  assert_no_file "$(section_dir jeap-audit)/index.md"   'the section must be moved, not copied'
  assert_json_field "$bb/libraries/_category_.json"            collapsed true
  assert_json_field "$bb/libraries/jeap-audit/_category_.json" collapsed true
}

test_unrouted_repos_fall_back_to_the_name_based_default() {
  categories_fixture
  repo_section jeap-something-starter <<<'# Starter'
  repo_section jeap-something-else    <<<'# Other'

  run_prepare

  local bb; bb="$(docs_dest)/building-blocks"
  assert_dir "$bb/spring-boot-starters/jeap-something-starter" 'a *starter* name defaults to starters'
  assert_dir "$bb/libraries/jeap-something-else"               'anything else defaults to libraries'
}

test_repos_are_numbered_per_subcategory() {
  categories_fixture
  repo_section jeap-audit <<<'# Audit'
  repo_section jeap-cli   <<<'# CLI'
  repo_section jeap-zzz   <<<'# Another library'

  run_prepare

  local bb; bb="$(docs_dest)/building-blocks"
  # Each subcategory counts from 100 independently.
  assert_json_field "$bb/libraries/jeap-audit/_category_.json" position 100
  assert_json_field "$bb/libraries/jeap-zzz/_category_.json"   position 110
  assert_json_field "$bb/tooling/jeap-cli/_category_.json"     position 100
}

test_a_route_to_an_undeclared_subcategory_is_created_and_labelled() {
  umbrella_fixture
  doc _categories <<'MD'
libraries | Libraries

jeap-audit = brand-new-bucket
MD
  repo_section jeap-audit <<<'# Audit'

  run_prepare

  local cat; cat="$(docs_dest)/building-blocks/brand-new-bucket/_category_.json"
  assert_json_field "$cat" label    'Brand New Bucket'
  assert_json_field "$cat" position 90
  assert_file "$(docs_dest)/building-blocks/brand-new-bucket/index.md"
  assert_dir  "$(docs_dest)/building-blocks/brand-new-bucket/jeap-audit"
}

test_unrecognized_category_lines_are_reported() {
  umbrella_fixture
  doc _categories <<'MD'
libraries | Libraries
this line has neither separator
MD

  run_prepare

  assert_output 'ignoring unrecognized line'
}

# Inbound links to a routed repo must follow it to its nested path, so curated
# content can keep linking to /docs/<repo> regardless of how it is bucketed.
test_links_to_routed_repos_follow_them_into_the_subcategory() {
  categories_fixture
  repo_section jeap-audit <<<'# Audit'
  doc using-jeap.md <<'MD'
# Using jEAP

- [section](/docs/jeap-audit/)
- [page](/docs/jeap-audit/page)
- [bare](/docs/jeap-audit)
- [absolute](https://jeap-admin-ch.github.io/docs/jeap-audit/page)
- [lookalike](/docs/jeap-audit-extra/page)
MD

  run_prepare

  local page; page="$(docs_dest)/using-jeap.md"
  assert_link "$page" section  '/docs/building-blocks/libraries/jeap-audit/'
  assert_link "$page" page     '/docs/building-blocks/libraries/jeap-audit/page'
  assert_link "$page" bare     '/docs/building-blocks/libraries/jeap-audit'
  # Folded to a site-internal link first (rule 3a), then re-pointed.
  assert_link "$page" absolute '/docs/building-blocks/libraries/jeap-audit/page'
  # A repo whose name merely starts with the routed one must not be caught.
  assert_link "$page" lookalike '/docs/jeap-audit-extra/page'
}

# ---------------------------------------------------------------------------
# getting-started — pinned first inside its own section, tree-wide
# ---------------------------------------------------------------------------
test_getting_started_is_pinned_first_within_its_section() {
  repo_section demo <<<'# Demo'
  doc demo/getting-started.md <<<'# Getting started'
  doc demo/nested/getting-started.md <<<'# Nested getting started'

  run_prepare

  assert_contains "$(section_dir demo)/getting-started.md" 'sidebar_position: 0'
  assert_contains "$(section_dir demo)/nested/getting-started.md" 'sidebar_position: 0' \
    'the pin applies tree-wide, not only at a section root'
}

test_getting_started_pin_overrides_source_front_matter() {
  repo_section demo <<<'# Demo'
  doc demo/getting-started.md <<'MD'
---
sidebar_position: 7
title: Kept title
---

# Getting started
MD

  run_prepare

  local page; page="$(section_dir demo)/getting-started.md"
  assert_contains "$page" 'sidebar_position: 0' 'the pin is forced'
  assert_not_contains "$page" 'sidebar_position: 7'
  assert_contains "$page" 'title: Kept title' 'the rest of the front matter survives'
}

test_getting_started_pin_is_inserted_into_front_matter_that_lacks_it() {
  repo_section demo <<<'# Demo'
  doc demo/getting-started.md <<'MD'
---
title: Kept title
---

# Getting started
MD

  run_prepare

  local page; page="$(section_dir demo)/getting-started.md"
  assert_contains "$page" 'sidebar_position: 0'
  assert_contains "$page" 'title: Kept title'
  assert_eq '2' "$(grep -c -- '^---$' "$page")" 'exactly one front-matter block'
}

test_a_getting_started_folder_is_pinned_as_a_category() {
  repo_section demo <<<'# Demo'
  doc demo/getting-started/index.md <<<'# Getting started'

  run_prepare

  local cat; cat="$(section_dir demo)/getting-started/_category_.json"
  assert_json_field "$cat" label    'Getting Started'
  assert_json_field "$cat" position 0
}

# ---------------------------------------------------------------------------
# Idempotency — the script runs on every build, sometimes over a tree a previous
# run already transformed.
# ---------------------------------------------------------------------------
test_a_second_run_changes_nothing() {
  categories_fixture
  repo_section jeap-audit <<'MD'
# Audit

- [doc](docs/usage.md#setup)
- [script](scripts/build.sh)
- [up](../README.md)

## License

Boilerplate.
MD
  doc jeap-audit/usage.md <<<'# Usage'
  doc jeap-audit/getting-started.md <<<'# Getting started'
  doc jeap-audit/_order <<<'usage'                  # a repo-root manifest is a nested one here
  doc jeap-audit/sub/_order <<<'page'
  doc jeap-audit/sub/page.md <<<'# Page'
  doc using-jeap.md <<<'# Using jEAP

- [section](/docs/jeap-audit/page)'

  run_prepare
  assert_contains "$(docs_dest)/building-blocks/libraries/jeap-audit/usage.md" 'sidebar_position: 1' \
    'the repo-root manifest was applied on the first run'
  cp -R "$DOCS_DEST" "$TMP_DIR/first-run"
  run_prepare

  local diff_out
  diff_out="$(diff -r "$TMP_DIR/first-run" "$DOCS_DEST" 2>&1)" ||
    fail "re-running prepare-docs.sh changed the tree:
$(printf '%s\n' "$diff_out" | sed 's/^/      /')"
}

# ---------------------------------------------------------------------------
# JME Examples — the dedicated top-level section for the jme-admin-ch org's
# example repos, assembled by clone-docs.sh's JME auto-discovery pass under
# docs/jme-examples/<repo>/ (README-only sections are the norm there).
# ---------------------------------------------------------------------------
test_jme_examples_section_gets_a_category_and_generated_landing_page() {
  doc _order <<<'what-is-jeap'
  doc what-is-jeap.md <<<'# What is jEAP'
  repo_section jme-examples/jme-widget-example <<<'# JME Widget Example

See [docs](docs/usage.md).'
  doc jme-examples/jme-widget-example/usage.md <<<'# Usage'

  run_prepare

  assert_json_field "$(section_dir jme-examples)/_category_.json" label 'jEAP Examples'
  assert_json_field "$(section_dir jme-examples)/_category_.json" collapsed true
  assert_contains "$(section_dir jme-examples)/index.md" 'jEAP Examples'
  assert_contains "$(section_dir jme-examples)/index.md" './jme-widget-example/'
  assert_json_field "$(section_dir jme-examples/jme-widget-example)/_category_.json" label 'jme-widget-example'
  assert_json_field "$(section_dir jme-examples/jme-widget-example)/_category_.json" collapsed true
  assert_link "$(section_dir jme-examples/jme-widget-example)/index.md" docs './usage.md'
}

# The landing page and each repo section should link back to the repo's GitHub
# source — examples should never be disconnected from their code.
test_jme_examples_landing_page_and_repo_sections_link_to_github() {
  doc _order <<<'what-is-jeap'
  doc what-is-jeap.md <<<'# What is jEAP'
  repo_section jme-examples/jme-widget-example <<<'# JME Widget Example

Some content.'

  run_prepare JME_REPO_WEB_BASE_URL="https://github.com/jme-admin-ch"

  assert_contains "$(section_dir jme-examples)/index.md" 'https://github.com/jme-admin-ch/jme-widget-example'
  assert_link "$(section_dir jme-examples/jme-widget-example)/index.md" 'Source on GitHub' \
    'https://github.com/jme-admin-ch/jme-widget-example'
}

test_jme_examples_repo_links_point_at_the_jme_org() {
  doc _order <<<'what-is-jeap'
  doc what-is-jeap.md <<<'# What is jEAP'
  repo_section jme-examples/jme-widget-example <<<'# JME Widget Example

- [build](build.gradle)'

  run_prepare JME_REPO_WEB_BASE_URL="https://github.com/jme-admin-ch"

  assert_link "$(section_dir jme-examples/jme-widget-example)/index.md" build \
    'https://github.com/jme-admin-ch/jme-widget-example/blob/main/build.gradle'
}

# The jme umbrella's docs/_examples manifest groups the landing page; the repo
# sections themselves (URLs, sidebar) are untouched.
jme_grouping_fixture() {
  doc _order <<<'what-is-jeap'
  doc what-is-jeap.md <<<'# What is jEAP'
  repo_section jme-examples/jme-a-example <<<'# A'
  repo_section jme-examples/jme-b-example <<<'# B'
  repo_section jme-examples/jme-c-example <<<'# C'
}

test_jme_examples_landing_page_is_grouped_by_the_examples_manifest() {
  jme_grouping_fixture
  doc jme-examples/_examples <<'MD'
# comment = ignored | too
second | Second Group
first  | First Group
jme-a-example = first
jme-b-example = second
MD

  run_prepare

  local idx; idx="$(section_dir jme-examples)/index.md"
  assert_contains "$idx" '## Second Group'
  assert_contains "$idx" '## First Group'
  assert_contains "$idx" '## Other'
  local order; order="$(grep -n '^## ' "$idx" | sed -E 's/^[0-9]+:## //' | paste -sd, -)"
  assert_eq 'Second Group,First Group,Other' "$order" 'groups follow the manifest order, Other last'
  assert_eq 'jme-b-example' "$(awk '/^## Second/{f=1;next} /^##/{f=0} f' "$idx" | grep -o 'jme-[a-z-]*example' | head -1)" \
    'a repo is listed under its routed group'
  assert_eq 'jme-c-example' "$(awk '/^## Other/{f=1;next} /^##/{f=0} f' "$idx" | grep -o 'jme-[a-z-]*example' | head -1)" \
    'an unrouted repo lands in Other'
  assert_eq 3 "$(grep -c '^- \[jme-' "$idx")" 'every repo is listed exactly once'
}

test_jme_examples_manifest_skips_empty_groups_and_warns_on_unknown_repos() {
  jme_grouping_fixture
  doc jme-examples/_examples <<'MD'
used   | Used
unused | Unused
jme-a-example = used
jme-b-example = used
jme-c-example = used
jme-gone-example = used
jme-d-example = undeclared
MD

  run_prepare

  local idx; idx="$(section_dir jme-examples)/index.md"
  assert_not_contains "$idx" '## Unused'
  assert_not_contains "$idx" '## Other' 'no Other group when every repo is routed'
  assert_output "routes unknown repo 'jme-gone-example'"
}

test_jme_examples_manifest_is_not_treated_as_a_doc_or_repo_section() {
  jme_grouping_fixture
  doc jme-examples/_examples <<'MD'
g | G
jme-a-example = g
MD
  local before; before="$(cat "$DOCS_DEST/jme-examples/_examples")"

  run_prepare

  local dir; dir="$(section_dir jme-examples)"
  assert_eq "$before" "$(cat "$dir/_examples")" 'the manifest file is left untouched (no front matter injected)'
  assert_not_contains "$dir/index.md" '_examples' 'the manifest is not listed on the landing page'
  assert_eq 3 "$(grep -c '^- \[jme-' "$dir/index.md")" 'only the repo sections are listed'
  [ ! -e "$dir/_examples/index.md" ] || fail 'the manifest must not become a section'
}

test_jme_examples_landing_page_stays_flat_without_a_manifest() {
  jme_grouping_fixture

  run_prepare

  local idx; idx="$(section_dir jme-examples)/index.md"
  assert_not_contains "$idx" '## '
  assert_eq 3 "$(grep -c '^- \[jme-' "$idx")"
}

test_jme_examples_grouped_landing_page_is_stable_across_reruns() {
  jme_grouping_fixture
  doc jme-examples/_examples <<<'g | G
jme-a-example = g'

  run_prepare
  cp "$(section_dir jme-examples)/index.md" "$TMP_DIR/first-landing.md"
  run_prepare

  assert_eq "$(cat "$TMP_DIR/first-landing.md")" "$(cat "$(section_dir jme-examples)/index.md")" \
    'the generated landing page is identical on a second run'
}

run_tests
