#!/usr/bin/env bash
#
# prepare-docs.sh — Step 2/2 of the jEAP documentation publication pipeline.
#
# Transforms an already-assembled `docs/` tree so it renders correctly on the
# Docusaurus GitHub Pages site. It operates IN PLACE on whatever is in DOCS_DEST,
# so it can run on content fetched by `clone-docs.sh` OR on a `docs/` tree you
# copied in manually (e.g. for local testing without the cloning step).
#
# All transformations are idempotent (safe to re-run):
#
#   1. Ordering    Applies the umbrella's order manifest (docs/_order) to the
#                  top-level curated content: each listed file gets a Docusaurus
#                  `sidebar_position`, each listed folder a positioned, labelled
#                  _category_.json. The order thus lives WITH the content in the
#                  umbrella repo — adding a section there needs no change here.
#                  The source repos stay free of generator-specific front matter;
#                  only these site copies get it, and files that already have
#                  front matter are left untouched. See the section-1 banner
#                  below for the manifest format.
#
#                  The same manifest works in any nested folder: a folder that
#                  ships its own `_order` (e.g. concepts/<topic>/_order in the
#                  umbrella, or docs/<sub>/_order in a repo) orders its direct
#                  children the same way (step 2f). Nested categories start
#                  collapsed and, unless the entry gives a `| Label`, carry no
#                  label of their own, so Docusaurus keeps labelling them by
#                  the title of their index.md.
#
#                  A "Getting started" page is pinned FIRST within its section,
#                  tree-wide: any getting-started.md (or getting-started/ folder)
#                  gets sidebar_position 0, so every documented repo that ships
#                  one shows it as its first sidebar entry (unpositioned siblings
#                  follow alphabetically). Forced, so it wins over source-shipped
#                  front matter too.
#
#   2. Repo sections  For each auto-discovered repo section (a top-level subfolder
#                  with an index.md, assembled by clone-docs.sh from a repo's
#                  README + docs/): removes the README's boilerplate sections
#                  (Changes/Note/License), inserts a "Source on
#                  GitHub" link after the title so the page is never disconnected
#                  from its repo, rewrites the README's docs/ and image links to
#                  the relocated paths, and writes a _category_.json labelled
#                  with the repo name. index.md is the
#                  section landing page (Docusaurus category index convention).
#
#   3. Link rewrite  Fixes links that are valid on GitHub but would break the
#                  Docusaurus build (onBrokenLinks: 'throw'):
#                    a) `](../README.md)` -> the umbrella repo's README on GitHub.
#                       (Points at the source repo root, which has no docs page.)
#                    b) absolute GitHub Pages URLs -> site-internal links, e.g.
#                       https://jeap-admin-ch.github.io/jeap-messaging/x -> /jeap-messaging/x
#                       (relevant once cross-repo links exist; harmless today).
#                  Intra-tree relative .md links are left untouched — they resolve
#                  correctly because the directory structure is preserved 1:1.
#                  Per repo section, a separate pass (run inside step 2) rewrites
#                  relative links that point at source-repo files which are NOT
#                  published as doc pages — links escaping docs/ via `..`, README
#                  links to files/dirs outside docs/, or links to non-doc assets
#                  (.sh/.conf/source) — into links to the file on GitHub.
#
# Configuration (environment variables):
#   DOCS_DEST          Docs directory to transform. Default: <site-root>/docs
#   UMBRELLA_REPO_URL  GitHub URL of the umbrella repo (target for ../README.md links).
#                      Default: https://github.com/jeap-admin-ch/jeap
#   SITE_BASE_URL      Public site URL whose absolute links are folded to internal ones.
#                      Default: https://jeap-admin-ch.github.io
#   REPO_WEB_BASE_URL  GitHub org base URL the source repos live under; used to build
#                      links to repository files that are not published as doc pages.
#                      Default: https://github.com/jeap-admin-ch
#
# Example:
#   bash scripts/prepare-docs.sh
#
set -euo pipefail

case "${1:-}" in
  -h|--help)
    cat <<'EOF'
Usage: bash scripts/prepare-docs.sh

Step 2/2 of the docs pipeline: transform an already-assembled docs/ tree IN PLACE
so it renders correctly on the Docusaurus site (sidebar ordering, category
metadata, link rewriting). Idempotent. Configured via environment variables (no
flags). Run scripts/clone-docs.sh first (or copy a docs/ tree in manually).

Environment variables (defaults in brackets):
  DOCS_DEST          Docs directory to transform. [<site-root>/docs]
  UMBRELLA_REPO_URL  Umbrella repo URL, target for ../README.md links.
                     [https://github.com/jeap-admin-ch/jeap]
  SITE_BASE_URL      Public site URL whose absolute links are folded to internal.
                     [https://jeap-admin-ch.github.io]
  REPO_WEB_BASE_URL  GitHub org base URL for links to non-published repo files.
                     [https://github.com/jeap-admin-ch]

Example:
  bash scripts/prepare-docs.sh
EOF
    exit 0
    ;;
esac

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SITE_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

DOCS_DEST="${DOCS_DEST:-$SITE_ROOT/docs}"
UMBRELLA_REPO_URL="${UMBRELLA_REPO_URL:-https://github.com/jeap-admin-ch/jeap}"
SITE_BASE_URL="${SITE_BASE_URL:-https://jeap-admin-ch.github.io}"
REPO_WEB_BASE_URL="${REPO_WEB_BASE_URL:-https://github.com/jeap-admin-ch}"

# JME (jEAP Microservice Examples) section, assembled by clone-docs.sh under
# DOCS_DEST/JME_DIR as README-only nested repo sections. Must match clone-docs.sh's
# JME_DIR/JME_ORG for the section to be found and its links rewritten correctly.
JME_DIR="${JME_DIR:-jme-examples}"
JME_ORG="${JME_ORG:-jme-admin-ch}"
JME_REPO_WEB_BASE_URL="${JME_REPO_WEB_BASE_URL:-https://github.com/$JME_ORG}"

log()  { printf '\n\033[1;34m==>\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33mWARN:\033[0m %s\n' "$*" >&2; }
die()  { printf '\n\033[1;31mERROR:\033[0m %s\n' "$*" >&2; exit 1; }

[ -d "$DOCS_DEST" ] || die "Docs directory not found: $DOCS_DEST (run clone-docs.sh or copy a docs/ tree in first)"

# ---------------------------------------------------------------------------
# 1. Ordering — apply the umbrella's order manifest (docs/_order) to the
#    top-level curated content, so the sidebar order lives WITH the content
#    instead of being hard-coded here. Adding a section in the umbrella means
#    adding a line to its _order; this script needs no change.
#
#    Manifest format (shipped by the umbrella at docs/_order, which the `root`
#    placement lands at the docs root). One entry per line, in display order:
#
#        what-is-jeap
#        using-jeap
#        building-blocks | Building Blocks
#
#    - Blank lines and `#` comments are ignored.
#    - Each entry names a top-level file or folder in the assembled tree; its
#      line number becomes the sidebar position.
#    - `| Label` is optional and sets a folder's category label (ignored for
#      files, which take their label from the page title / front matter); a
#      folder with no label defaults to its prettified name (foo-bar -> Foo Bar).
#    - Files get sidebar_position front matter (skipped if the file already
#      ships its own front matter — the source wins). Folders get a
#      _category_.json. Auto-discovered repo sections (step 2) sort after these.
#    - `_order` is underscore-prefixed, so Docusaurus ignores it as a route.
#
#    A nested folder's `_order` uses the same format and orders that folder's
#    direct children only (an entry containing a path separator is rejected);
#    it is applied in step 2f, once the tree has its final shape. Differences
#    to the root manifest: categories start collapsed, and a folder entry
#    without `| Label` gets no label (Docusaurus then uses the index.md title).
# ---------------------------------------------------------------------------

# Prepend sidebar_position front matter to a top-level page. No-op if the file
# is absent or already starts with a front-matter block (source front matter wins).
set_position() {  # <relative-file> <position>
  local rel="$1" pos="$2"
  local f="$DOCS_DEST/$rel"
  [ -f "$f" ] || { warn "ordering: $rel not present — skipping"; return 0; }
  if [ "$(head -n 1 "$f")" = "---" ]; then
    log "ordering: $rel already has front matter — leaving as is"
    return 0
  fi
  log "ordering: setting sidebar_position=$pos on $rel"
  local tmp; tmp="$(mktemp)"
  {
    printf -- '---\nsidebar_position: %s\n---\n\n' "$pos"
    cat "$f"
  } > "$tmp"
  mv "$tmp" "$f"
}

# Pin a page to a sidebar position, FORCING it even when the file
# already ships front matter (unlike set_position, which yields to source front
# matter). Replaces an existing sidebar_position inside the first front-matter
# block, inserts one when the block lacks it, or prepends a block when absent.
force_position() {  # <relative-file> <position>
  local rel="$1" pos="$2"
  local f="$DOCS_DEST/$rel"
  [ -f "$f" ] || { warn "ordering: $rel not present — skipping"; return 0; }
  log "ordering: pinning sidebar_position=$pos on $rel"
  if [ "$(head -n 1 "$f")" = "---" ]; then
    POS="$pos" perl -0777 -i -pe '
      s{\A(---\n)(.*?\n)(---\n)}{
        my ($open, $body, $close) = ($1, $2, $3);
        $body =~ s/^sidebar_position:.*\n/"sidebar_position: $ENV{POS}\n"/me
          or $body = "sidebar_position: $ENV{POS}\n" . $body;
        $open . $body . $close;
      }se;
    ' "$f"
  else
    local tmp; tmp="$(mktemp)"
    { printf -- '---\nsidebar_position: %s\n---\n\n' "$pos"; cat "$f"; } > "$tmp"
    mv "$tmp" "$f"
  fi
}

# Write a folder's _category_.json (label + position). index.md inside the
# folder stays the category landing page (no "link" key — index convention).
# An empty <label> omits the key, so Docusaurus falls back to the title of the
# folder's index.md. The optional <collapsed> arg (default "true") sets whether
# the category starts collapsed in the sidebar; top-level categories pass
# "false" so they render expanded initially.
write_category() {  # <dir> <label> <position> [collapsed]
  local dir="$1" label="$2" pos="$3" collapsed="${4:-true}" encoded=""
  log "ordering: category $(basename "$dir") -> position $pos (label: ${label:-<from index.md>}, collapsed: $collapsed)"
  if [ -n "$label" ]; then
    # The label is a free-text manifest entry: encode it as a JSON string (core
    # Perl module) so quotes, backslashes and control characters stay valid.
    # "--" keeps a label starting with "-" from being read as a Perl switch.
    encoded="$(perl -MJSON::PP -e 'print JSON::PP->new->allow_nonref->encode($ARGV[0])' -- "$label")" ||
      die "ordering: cannot encode category label '$label' for $dir"
  fi
  {
    printf '{\n'
    [ -z "$encoded" ] || printf '  "label": %s,\n' "$encoded"
    printf '  "position": %s,\n  "collapsed": %s\n}\n' "$pos" "$collapsed"
  } > "$dir/_category_.json"
}

# Prettify a file or folder name into a label: foo-bar -> Foo Bar.
label_from_name() {  # <name>
  printf '%s' "$1" | sed -E 's/[-_]/ /g; s/(^| )([a-z])/\1\U\2/g'
}

# Apply one folder's `_order` manifest to that folder's direct children (see the
# banner above for the format). <scope> is "root" for the umbrella's top-level
# manifest (categories expanded, default labels derived from the name, folders
# recorded in MANIFEST_DIRS) or "nested" for any other folder (categories
# collapsed, no label unless given). Sets ORDER_LAST_POS to the number of
# positions consumed, so the caller can place further entries after them.
apply_order_manifest() {  # <dir> <scope>
  local dir="$1" scope="$2" manifest="$1/_order"
  local rel="${dir#"$DOCS_DEST"}"; rel="${rel#/}"        # "" for the root
  local pos=0 line entry label name
  log "ordering: applying manifest ${rel:+$rel/}_order"
  while IFS= read -r line || [ -n "$line" ]; do
    line="${line%%#*}"                                   # strip trailing comment
    line="$(printf '%s' "$line" | sed -E 's/^[[:space:]]+//; s/[[:space:]]+$//')"
    [ -n "$line" ] || continue                           # skip blank/comment-only lines
    entry="$line"; label=""
    case "$line" in
      *"|"*)
        entry="$(printf '%s' "$line" | sed -E 's/[[:space:]]*\|.*$//')"
        label="$(printf '%s' "$line" | sed -E 's/^[^|]*\|[[:space:]]*//')"
        ;;
    esac
    name="${entry%.md}"                                  # tolerate a .md suffix
    case "$name" in
      ""|.|..|*/*)
        warn "ordering: manifest entry '$entry' in ${rel:+$rel/}_order must name a direct child — skipping"
        continue
        ;;
    esac
    pos=$((pos + 1))
    if [ -d "$dir/$name" ]; then
      if [ "$scope" = root ]; then
        [ -n "$label" ] || label="$(label_from_name "$name")"
        # Top-level categories render expanded by default (collapsed: false).
        write_category "$dir/$name" "$label" "$pos" false
        MANIFEST_DIRS="$MANIFEST_DIRS $name"
      else
        write_category "$dir/$name" "$label" "$pos" true
      fi
    elif [ -f "$dir/$name.md" ]; then
      set_position "${rel:+$rel/}$name.md" "$pos"
    else
      warn "ordering: manifest entry '$entry' not found in ${dir} — skipping"
    fi
  done < "$manifest"
  ORDER_LAST_POS=$pos
}

# Folders claimed by the manifest — recorded so the repo-section loop (step 2)
# skips them and never applies its README/link transforms to curated sections.
MANIFEST_DIRS=""

ORDER_FILE="$DOCS_DEST/_order"
ORDER_LAST_POS=0
if [ -f "$ORDER_FILE" ]; then
  apply_order_manifest "$DOCS_DEST" root
else
  warn "ordering: no manifest at $ORDER_FILE — top-level entries fall back to Docusaurus' default (alphabetical) order"
fi
pos=$ORDER_LAST_POS

# ---------------------------------------------------------------------------
# 1c. jEAP Examples — a dedicated top-level category (jme-examples/) for the
#     JME (jEAP Microservice Examples) repos assembled by clone-docs.sh's JME
#     auto-discovery pass. Sorted after the _order manifest's own entries, right
#     before the flat/auto-discovered jeap-admin-ch repo sections. The landing
#     page is generated here (there is no umbrella README to reuse — the JME
#     umbrella repo is intentionally excluded) and simply lists the repos found,
#     each linking both to its doc page and to its GitHub repository. Labelled
#     "jEAP Examples" (not "JME") to match the rest of the sidebar's "jEAP *"
#     naming; the JME acronym is an internal detail, not user-facing. Starts
#     COLLAPSED (unlike other top-level categories): it has many more entries
#     than any other sidebar section, and expanding it by default made the
#     sidebar unreadable on first load.
# ---------------------------------------------------------------------------
if [ -d "$DOCS_DEST/$JME_DIR" ]; then
  log "JME: labelling section $JME_DIR and generating its landing page"
  jme_pos=$((pos + 1))
  write_category "$DOCS_DEST/$JME_DIR" "jEAP Examples" "$jme_pos" true
  MANIFEST_DIRS="$MANIFEST_DIRS $JME_DIR"

  # Optional grouping manifest shipped by the jme umbrella repo (docs/_examples,
  # copied here by clone-docs.sh): "<id> | <Label>" declares a group in display
  # order, "<repo> = <id>" routes a repo into it. Repos it does not route (or
  # routes to an undeclared group) land in a trailing "Other" group; without the
  # manifest the list stays flat.
  jme_manifest="$DOCS_DEST/$JME_DIR/_examples"
  jme_cat_ids=(); jme_cat_labels=(); jme_routes=""
  if [ -f "$jme_manifest" ]; then
    while IFS= read -r line || [ -n "$line" ]; do
      line="${line%%#*}"
      case "$line" in
        *=*) r="$(printf '%s' "${line%%=*}" | xargs)"; c="$(printf '%s' "${line#*=}" | xargs)"
             [ -n "$r" ] && [ -n "$c" ] && jme_routes="$jme_routes $r=$c" ;;
        *\|*) c="$(printf '%s' "${line%%|*}" | xargs)"; l="$(printf '%s' "${line#*|}" | xargs)"
             [ -n "$c" ] && [ -n "$l" ] && { jme_cat_ids+=("$c"); jme_cat_labels+=("$l"); } ;;
      esac
    done < "$jme_manifest"
  fi

  jme_repos=()
  while IFS= read -r rdir; do
    [ -f "$rdir/index.md" ] && jme_repos+=("$(basename "$rdir")")
  done < <(printf '%s\n' "$DOCS_DEST/$JME_DIR"/*/ | LC_ALL=C sort)

  jme_group_of() {  # <repo> -> declared group id, or empty
    local entry id
    for entry in $jme_routes; do
      [ "${entry%%=*}" = "$1" ] || continue
      for id in "${jme_cat_ids[@]}"; do [ "$id" = "${entry#*=}" ] && { printf '%s' "$id"; return; }; done
    done
  }

  jme_print_group() {  # <heading> <group id or empty for "Other">
    local heading="$1" gid="$2" rname lines=""
    for rname in ${jme_repos[@]+"${jme_repos[@]}"}; do
      [ "$(jme_group_of "$rname")" = "$gid" ] || continue
      lines="$lines$(printf -- '- [%s](./%s/) ([source](%s/%s))' "$rname" "$rname" "$JME_REPO_WEB_BASE_URL" "$rname")"$'\n'
    done
    [ -n "$lines" ] || return 0
    [ -z "$heading" ] || printf '## %s\n\n' "$heading"
    printf '%s\n' "$lines"
  }

  for entry in $jme_routes; do
    case " ${jme_repos[*]-} " in
      *" ${entry%%=*} "*) ;;
      *) warn "JME: _examples routes unknown repo '${entry%%=*}'" ;;
    esac
  done

  {
    printf '# jEAP Examples\n\n'
    printf 'Example projects demonstrating how to use jEAP building blocks, sourced from the\n'
    printf '[%s](%s) GitHub organization.\n\n' "$JME_ORG" "$JME_REPO_WEB_BASE_URL"
    if [ "${#jme_cat_ids[@]}" -eq 0 ]; then
      jme_print_group "" ""
    else
      for i in "${!jme_cat_ids[@]}"; do
        jme_print_group "${jme_cat_labels[$i]}" "${jme_cat_ids[$i]}"
      done
      jme_print_group "Other" ""
    fi
  } > "$DOCS_DEST/$JME_DIR/index.md"
fi

# ---------------------------------------------------------------------------
# 1b. Categories — route the auto-discovered repo sections (step 2) into App
#     Building Blocks subcategories instead of letting them sit flat at the top
#     level. The mapping lives WITH the content in the umbrella's docs/_categories
#     (see that file's header for the format): category lines (<folder> | <Label>)
#     define the subcategories in sidebar order, routing lines (<repo> = <folder>)
#     assign individual repos. Defaults for an unrouted repo: name contains
#     "starter" -> spring-boot-starters, otherwise -> libraries. If the manifest
#     is absent this is a no-op and repo sections fall back to flat placement.
# ---------------------------------------------------------------------------
BB_DIR="building-blocks"            # App Building Blocks folder (claimed by _order)
CATEGORIES_FILE="$DOCS_DEST/_categories"
ROUTES=""                            # space-separated "repo=folder" routing entries
CAT_COUNTS=""                        # space-separated "folder=count" (per-category repo counter)
CATEGORIES_ENABLED=0

# Resolve a routing alias (the friendly names) to a category folder.
resolve_alias() {  # <folder-or-alias>
  case "$1" in
    library)    printf 'libraries' ;;
    starter)    printf 'spring-boot-starters' ;;
    tool)       printf 'tooling' ;;
    reusablems) printf 'reusable-microservices' ;;
    *)          printf '%s' "$1" ;;
  esac
}

# Category folder for a repo: explicit route > "starter" default > libraries.
# Prints nothing when categories are disabled (flat fallback).
category_for_repo() {  # <repo>
  local repo="$1" entry
  [ "$CATEGORIES_ENABLED" = "1" ] || return 0
  for entry in $ROUTES; do
    [ "${entry%%=*}" = "$repo" ] && { printf '%s' "${entry##*=}"; return 0; }
  done
  case "$repo" in
    *starter*) printf 'spring-boot-starters' ;;
    *)         printf 'libraries' ;;
  esac
}

# Next sidebar position within a category (100, 110, … per folder), tracked in
# CAT_COUNTS so each subcategory lists its repos in the order they are processed.
# The position is returned in the global CAT_POS instead of being printed: a
# caller reading it through a command substitution would run the whole function
# in a subshell, discarding the CAT_COUNTS update and handing every repo in a
# category the same position.
next_cat_pos() {  # <folder> -> CAT_POS
  local folder="$1" n=0 found=0 newlist="" tok
  for tok in $CAT_COUNTS; do
    if [ "${tok%%=*}" = "$folder" ]; then
      n="${tok##*=}"; found=1; newlist="$newlist ${folder}=$((n + 1))"
    else
      newlist="$newlist $tok"
    fi
  done
  [ "$found" = "1" ] || newlist="$newlist ${folder}=1"
  CAT_COUNTS="$newlist"
  CAT_POS="$((100 + n * 10))"
}

if [ -f "$CATEGORIES_FILE" ]; then
  CATEGORIES_ENABLED=1
  log "categories: applying manifest $CATEGORIES_FILE"
  cat_pos=0
  while IFS= read -r line || [ -n "$line" ]; do
    line="${line%%#*}"
    line="$(printf '%s' "$line" | sed -E 's/^[[:space:]]+//; s/[[:space:]]+$//')"
    [ -n "$line" ] || continue
    case "$line" in
      *"|"*)                                            # category definition
        folder="$(printf '%s' "$line" | sed -E 's/[[:space:]]*\|.*$//')"
        label="$(printf '%s' "$line" | sed -E 's/^[^|]*\|[[:space:]]*//')"
        cat_pos=$((cat_pos + 1))
        cdir="$DOCS_DEST/$BB_DIR/$folder"
        if [ ! -d "$cdir" ]; then
          warn "categories: subcategory '$folder' has no folder under $BB_DIR — creating a stub landing page"
          mkdir -p "$cdir"
          printf '# %s\n' "$label" > "$cdir/index.md"
        fi
        write_category "$cdir" "$label" "$cat_pos"
        ;;
      *"="*)                                            # repo routing
        repo="$(printf '%s' "$line" | sed -E 's/[[:space:]]*=.*$//')"
        dest="$(resolve_alias "$(printf '%s' "$line" | sed -E 's/^[^=]*=[[:space:]]*//')")"
        ROUTES="$ROUTES ${repo}=${dest}"
        ;;
      *)
        warn "categories: ignoring unrecognized line '$line'"
        ;;
    esac
  done < "$CATEGORIES_FILE"
fi

# Remove the boilerplate sections of a README-derived landing page: each level-2
# Changes/Changelog/Change Log/Note(s)/License heading together with its body,
# up to the next level-1 or level-2 heading. The page is the README, and these
# sections only point at the repo's CHANGELOG.md and LICENSE (files without a doc
# page) and at the jEAP or JME umbrella repo, none of which belongs on the site.
#
# Only the section is removed, never the rest of the page: many READMEs carry
# their boilerplate near the top, and cutting the page off there instead dropped
# whole "Getting started" chapters and broke anchors pointing into them.
#
# A heading must start the line and its first word must be the boilerplate word,
# so "## Licensing model" or "### License" stay. Lines inside fenced code blocks
# are never taken for headings: a "# comment" in a shell snippet is not one.
remove_readme_boilerplate() {  # <file>
  perl -i -ne '
    BEGIN {
      $boilerplate = qr/^##\s+(?:[Cc]hangelog|[Cc]hange\s+[Ll]og|[Cc]hanges?|[Nn]otes?|[Ll]icen[sc]e)(?:\s.*)?$/;
    }
    if ($fence_len) {
      # A fence closes with a run of the same character, at least as long.
      $fence_len = 0 if /^ {0,3}(\Q$fence_char\E+)\s*$/ && length($1) >= $fence_len;
    } elsif (/^ {0,3}(`{3,}|~{3,})/) {
      ($fence_char, $fence_len) = (substr($1, 0, 1), length($1));
    } elsif (/^##?(?:\s|$)/) {
      $skip = /$boilerplate/;
    }
    print unless $skip;
  ' "$1"
}

# ---------------------------------------------------------------------------
# 2. Repo sections — process each auto-discovered repo folder (a top-level
#    subfolder with an index.md that the order manifest did NOT claim). Folders
#    are processed in alphabetical order so the sidebar lists repos A->Z;
#    positions start at 100 and step by 10 so auto-discovered repos sort after
#    the manifest-ordered umbrella content (positions 1..N).
#
#    The folder list is sorted explicitly with LC_ALL=C: bash already expands
#    globs in sorted order, but pinning the collation to byte order keeps the
#    ordering identical regardless of the runner's locale (local vs CI). The
#    loop reads from a process substitution (not a pipe) so repo_pos survives.
# ---------------------------------------------------------------------------
# Rewrite relative links in a repo section that point at source-repo files which
# are NOT published as doc pages — links escaping docs/ via `..`, README links to
# files/dirs outside docs/, links to non-doc assets (.sh/.conf/source) — into
# links to the file in the public GitHub repository. Each link target is resolved
# back to its path in the SOURCE repo (the README lands at the repo root; every
# other page came from the repo's docs/, flattened up one level here), so the
# GitHub URL points at the real file. Links that resolve to a file present in the
# assembled section (other doc pages, co-located images) are left untouched.
# Runs BEFORE the docs/ link normalization (2b) so it sees the original targets.
# GitHub redirects /blob/main/<dir> -> /tree/main/<dir>, so one blob form serves
# both files and directories.
rewrite_repo_file_links() {  # <repo> <section-dir>
  local repo="$1" section="${2%/}" f rel d repodir
  while IFS= read -r -d '' f; do
    rel="${f#"$section"/}"
    case "$rel" in
      index.md)   repodir="" ;;                       # from the repo's README.md (root)
      modules.md) repodir="docs" ;;                   # from the repo's docs/index.md
      *) d="$(dirname "$rel")"; [ "$d" = "." ] && repodir="docs" || repodir="docs/$d" ;;
    esac
    REPO="$repo" REPO_WEB_BASE="$REPO_WEB_BASE_URL" REPODIR="$repodir" SECTION="$section" \
      perl -i -pe '
BEGIN {
  $repo = $ENV{REPO}; $webbase = $ENV{REPO_WEB_BASE};
  $repodir = $ENV{REPODIR}; $section = $ENV{SECTION};
  # Normalize <repodir>/<target> to a repo-root-relative path; undef if it
  # escapes above the repo root (cannot be expressed as a repo file link).
  sub norm {
    my ($dir, $p) = @_;
    my $c = $dir eq "" ? $p : "$dir/$p";
    my @out;
    for my $seg (split m{/}, $c) {
      next if $seg eq "" || $seg eq ".";
      if ($seg eq "..") { return undef unless @out; pop @out; }
      else { push @out, $seg; }
    }
    return join("/", @out);
  }
  # Map a repo-root-relative path to its location in the assembled section, or
  # "" when the repo path has no published page (lives outside docs/).
  sub translate {
    my ($r) = @_;
    return "index.md"   if $r eq "README.md";
    return "modules.md" if $r eq "docs/index.md";
    return $1           if $r =~ m{^docs/(.+)$};
    return "";
  }
  sub rw {
    my ($url) = @_;
    return $url if $url =~ m{^(?:[a-zA-Z][a-zA-Z0-9+.\-]*:|//|/|#)};  # scheme/root/anchor
    my ($p, $suf) = $url =~ m{^([^#?]*)([#?].*)?$};
    $suf = "" unless defined $suf;
    return $url if $p eq "";
    my $r = norm($repodir, $p);
    return $url unless defined $r;
    return $url if $r eq "";
    my $a = translate($r);
    return $url if $a ne "" && -e "$section/$a";       # resolves to a real file here
    return "$webbase/$repo/blob/main/$r$suf";
  }
}
s{\]\(([^)\s]+)((?:\s+[^)]*)?)\)}{"](" . rw($1) . $2 . ")"}ge;
' "$f"
  done < <(find "$section" -type f -name '*.md' -print0)
}

repo_pos=100
MOVED_LINKS=""                        # "repo|docs/<new path>" entries for step 3b
while IFS= read -r dir; do
  repo="$(basename "$dir")"
  # Skip folders the manifest already positioned (curated umbrella sections).
  case " $MANIFEST_DIRS " in *" $repo "*) continue ;; esac
  [ -f "$dir/index.md" ] || continue

  # Route this repo into an App Building Blocks subcategory when the _categories
  # manifest is present; otherwise leave it flat at the top level (positions
  # 100+). Moving happens before the per-repo transforms so they run at the
  # final location; the glob below was expanded up front, so the move is safe.
  cat_folder="$(category_for_repo "$repo")"
  if [ -n "$cat_folder" ]; then
    catdir="$DOCS_DEST/$BB_DIR/$cat_folder"
    if [ ! -f "$catdir/_category_.json" ]; then
      # Routed to a category not declared in _categories — create + label it so
      # the build stays valid (placed after the declared categories).
      label="$(label_from_name "$cat_folder")"
      mkdir -p "$catdir"
      [ -f "$catdir/index.md" ] || printf '# %s\n' "$label" > "$catdir/index.md"
      write_category "$catdir" "$label" 90
    fi
    mv "$dir" "$catdir/$repo"
    dir="$catdir/$repo"
    next_cat_pos "$cat_folder"; pos="$CAT_POS"
    MOVED_LINKS="$MOVED_LINKS ${repo}|docs/$BB_DIR/$cat_folder/$repo"
  else
    pos="$repo_pos"
    repo_pos=$((repo_pos + 10))
  fi

  log "repo section: $repo (-> ${cat_folder:-<top level>}, position $pos)"

  # 2a. Remove the README's boilerplate sections from the landing page.
  remove_readme_boilerplate "$dir/index.md"

  # Add a "source on GitHub" link right after the H1 title (same rationale as
  # the JME repo sections below: a doc page should never be disconnected from
  # its repo).
  REPO_SOURCE_URL="$REPO_WEB_BASE_URL/$repo" perl -i -pe '
    if (!$done && /^#[^#]/) { $_ .= "\n[Source on GitHub]($ENV{REPO_SOURCE_URL})\n"; $done = 1; }
  ' "$dir/index.md"

  # 2a-bis. Rewrite links to source-repo files that have no published doc page
  #     (escaping docs/ via .., README links outside docs/, non-doc assets) to
  #     point at the file on GitHub. Runs before 2b so it sees original targets.
  rewrite_repo_file_links "$repo" "$dir"

  # 2b. Rewrite the README's links so they resolve after relocation. A leading
  #     `./` is optional so both `docs/x.md` and `./docs/x.md` are covered, and a
  #     trailing `#anchor` is carried across so a README may deep-link into a page:
  #       docs/index.md      -> ./modules.md   (collision rename done by clone-docs)
  #       docs/<x>.md        -> ./<x>.md       (sibling subpages)
  #       docs/<x>.md#<a>    -> ./<x>.md#<a>   (same, keeping the anchor)
  #       docs/images/       -> images/        (co-located assets; covers ![..](..))
  #     The target is matched with [^)#]+ rather than [^)]+ so the fragment cannot be
  #     swallowed into the file name; without the optional group such a link stayed
  #     unrewritten and resolved to a path that does not exist on the site.
  find "$dir" -type f -name '*.md' -print0 | while IFS= read -r -d '' f; do
    sed -i -E \
      -e 's|\]\((\./)?docs/index\.md(#[^)]*)?\)|](./modules.md\2)|g' \
      -e 's|\]\((\./)?docs/([^)#]+)\.md(#[^)]*)?\)|](./\2.md\3)|g' \
      -e 's|\]\((\./)?docs/images/|](images/|g' \
      "$f"
  done

  # 2c. Label the section with the repo name and position it after the umbrella.
  #     index.md is auto-detected as the category landing page, so no "link" key
  #     here (that would conflict with the index convention).
  cat > "$dir/_category_.json" <<JSON
{
  "label": "$repo",
  "position": $pos
}
JSON
done < <(printf '%s\n' "$DOCS_DEST"/*/ | LC_ALL=C sort)

# ---------------------------------------------------------------------------
# 2e. JME repo sections — same per-repo transforms as step 2, applied to each
#     repo nested one level under $JME_DIR (docs/$JME_DIR/<repo>/). Kept as a
#     separate loop rather than folded into step 2's top-level glob, since JME
#     repos sit one directory deeper and use JME_REPO_WEB_BASE_URL (a different
#     org) for their non-published-file GitHub links.
# ---------------------------------------------------------------------------
if [ -d "$DOCS_DEST/$JME_DIR" ]; then
  jme_repo_pos=100
  while IFS= read -r dir; do
    repo="$(basename "$dir")"
    [ -f "$dir/index.md" ] || continue
    pos="$jme_repo_pos"
    jme_repo_pos=$((jme_repo_pos + 10))

    log "JME repo section: $repo (position $pos)"

    remove_readme_boilerplate "$dir/index.md"

    # Add a "source on GitHub" link right after the H1 title so the example
    # is never disconnected from its repo (feedback: examples "hang in the
    # air" without an obvious way back to the code).
    JME_SOURCE_URL="$JME_REPO_WEB_BASE_URL/$repo" perl -i -pe '
      if (!$done && /^#[^#]/) { $_ .= "\n[Source on GitHub]($ENV{JME_SOURCE_URL})\n"; $done = 1; }
    ' "$dir/index.md"

    REPO_WEB_BASE_URL="$JME_REPO_WEB_BASE_URL" rewrite_repo_file_links "$repo" "$dir"

    find "$dir" -type f -name '*.md' -print0 | while IFS= read -r -d '' f; do
      sed -i -E \
        -e 's|\]\((\./)?docs/index\.md(#[^)]*)?\)|](./modules.md\2)|g' \
        -e 's|\]\((\./)?docs/([^)#]+)\.md(#[^)]*)?\)|](./\2.md\3)|g' \
        -e 's|\]\((\./)?docs/images/|](images/|g' \
        "$f"
    done

    cat > "$dir/_category_.json" <<JSON
{
  "label": "$repo",
  "position": $pos
}
JSON
  done < <(printf '%s\n' "$DOCS_DEST/$JME_DIR"/*/ | LC_ALL=C sort)
fi

# ---------------------------------------------------------------------------
# 2f. Nested order manifests — every folder below the root that ships an
#     `_order` orders its own direct children (format and rules: section 1).
#     Runs after step 2 so a manifest inside a repo section is found at the
#     section's final location (routed sections were moved), and before 2d so
#     the getting-started pin still wins over a manifest position. A folder
#     entry replaces the folder's category metadata as a whole, so a listed
#     repo section takes its label from its index.md title (the README heading)
#     instead of the repo name written in step 2, unless `| Label` is given.
# ---------------------------------------------------------------------------
while IFS= read -r -d '' manifest; do
  apply_order_manifest "$(dirname "$manifest")" nested
done < <(find "$DOCS_DEST" -mindepth 2 -type f -name '_order' -print0 | LC_ALL=C sort -z)

# ---------------------------------------------------------------------------
# 2d. Pin "Getting started" first within its section — applied tree-wide, so
#     every documented repo section (and any curated folder) that ships a
#     getting-started page shows it as its first entry. A sidebar_position of 0
#     wins the top slot; unpositioned siblings fall to Docusaurus' alphabetical
#     order after it (lodash orderBy sorts a missing position as undefined =
#     last). Forced, so it beats source-shipped front matter too. Covers both a
#     getting-started.md page and a getting-started/ subsection.
# ---------------------------------------------------------------------------
log "ordering: pinning getting-started pages first within their sections"
while IFS= read -r -d '' f; do
  force_position "${f#"$DOCS_DEST"/}" 0
done < <(find "$DOCS_DEST" -type f -name 'getting-started.md' -print0)
while IFS= read -r -d '' d; do
  write_category "$d" "Getting Started" 0
done < <(find "$DOCS_DEST" -type d -name 'getting-started' -print0)

# ---------------------------------------------------------------------------
# 3. Link rewriting — applied to every Markdown file. Uses '|' as the sed
#    delimiter so the URLs (which contain '/' and '#') need no escaping there;
#    only the regex-special '.' in SITE_BASE_URL is escaped.
# ---------------------------------------------------------------------------
log "links: rewriting ../README.md and absolute site URLs in $DOCS_DEST"
site_re="$(printf '%s' "$SITE_BASE_URL" | sed 's/\./\\./g')"
find "$DOCS_DEST" -type f -name '*.md' -print0 | while IFS= read -r -d '' f; do
  sed -i -E \
    -e "s|\]\((\.\./)+README\.md\)|](${UMBRELLA_REPO_URL}#readme)|g" \
    -e "s|\]\(${site_re}/|](/|g" \
    "$f"
done

# 3b. Routed-repo links — rewrite content links that point at a routed repo's
#     old top-level path (/docs/<repo>) to its new nested path under
#     building-blocks/<category>/. Runs after 3a (which has already folded
#     absolute site URLs to /docs/<repo>). Keeps curated content decoupled from
#     the routing: recategorizing a repo updates its inbound links for free.
#     The trailing ([/)]) match covers both `/docs/<repo>/...` and `/docs/<repo>)`.
if [ -n "$MOVED_LINKS" ]; then
  log "links: rewriting routed repo paths (/docs/<repo> -> nested) in $DOCS_DEST"
  for entry in $MOVED_LINKS; do
    repo="${entry%%|*}"; newbase="${entry##*|}"
    find "$DOCS_DEST" -type f -name '*.md' -print0 | while IFS= read -r -d '' f; do
      sed -i -E "s|\]\(/docs/${repo}([/)])|](/${newbase}\1|g" "$f"
    done
  done
fi

log "prepare step complete for $DOCS_DEST"
