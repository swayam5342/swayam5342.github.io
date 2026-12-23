#!/usr/bin/env bash
# Regenerates sitemap.xml and the Projects list in index.html from every repo with GitHub Pages.
# Needs: gh (authenticated, or GH_TOKEN set) and curl.
set -euo pipefail
cd "$(dirname "$0")/.."

OWNER=swayam5342
SITE=https://github.swayam.li
# The user site itself, and websitev2 (a copy of the portfolio whose canonical points to swayam.li).
EXCLUDE=" $OWNER.github.io websitev2 "

CURL=(curl -s --max-time 20 --retry 3)
[[ $(curl -V) == *Schannel* ]] && CURL+=(--ssl-no-revoke) # Windows curl fails revocation checks on some networks

die() { echo "error: $*" >&2; exit 1; }
esc() { sed -e 's/&/\&amp;/g' -e 's/</\&lt;/g' -e 's/>/\&gt;/g' -e 's/"/\&quot;/g' <<<"$1"; }

# Sets $body to the page at $1, or to nothing on a 404. Anything else aborts the run.
fetch() {
  local out code
  out=$("${CURL[@]}" -w '\n%{http_code}' "$1") || true
  code=${out##*$'\n'}
  body=${out%$'\n'*}
  case $code in
    200) ;;
    404) body= ;;
    *) die "HTTP $code at $1" ;;
  esac
}

# True if $1 is a <urlset> (an index can't be nested in ours) and every <loc> is under $2; Google drops cross-host entries.
own_sitemap() {
  local locs
  locs=$(grep -o '<loc>[^<]*' <<<"$1") &&
    grep -q '<urlset' <<<"$1" &&
    ! grep -qvF "<loc>$2" <<<"$locs"
}

# Captured first: a failure inside < <(...) would go unnoticed and drop projects.
repos=$(gh api "users/$OWNER/repos?per_page=100" --paginate \
  --jq '.[] | select(.has_pages) | [.name, (.description // "")] | @tsv' | LC_ALL=C sort -f)

urls=() subs=() items=() llms=()
while IFS=$'\t' read -r name desc; do
  [[ $name ]] || continue
  [[ $EXCLUDE == *" $name "* ]] && continue
  # The Pages API needs Pages access on each repo, which GITHUB_TOKEN lacks; the github.io redirect gives the same final URL.
  read -r code url < <("${CURL[@]}" -IL -o /dev/null -w '%{http_code} %{url_effective}' "https://$OWNER.github.io/$name/") || true
  case $code in
    200) ;;
    404) echo "skipped $name: HTTP 404 at $url" >&2; continue ;;
    *) die "$name: HTTP $code at $url" ;; # an outage must not delete the project from the list
  esac
  [[ $url == "http://${SITE#https://}/"* ]] && url=https://${url#http://} # "Enforce HTTPS" is off
  items+=("    <li><a href=\"$url\">$(esc "${name//[-_]/ }")</a>${desc:+ <span>$(esc "$desc")</span>}</li>")
  llms+=("- [${name//[-_]/ }]($url)${desc:+: $desc}")
  [[ $url == "$SITE/"* ]] || continue # has its own custom domain: linked above, not in our sitemap

  # Use the project's own sitemap if it is valid, else list just its home page.
  found=
  for f in sitemap.xml sitemap-0.xml; do # Astro writes sitemap-0.xml
    fetch "$url$f"
    if own_sitemap "$body" "$url"; then found=$url$f; break; fi
    if grep -q '<urlset' <<<"$body"; then
      bad=$(grep -o '<loc>[^<]*' <<<"$body" | grep -vF "<loc>$url" | sed -n 1p || true)
      echo "warning: ignoring $url$f: every <loc> must start with $url (found: ${bad#<loc>})" >&2
    fi
  done
  if [[ $found ]]; then subs+=("$found"); else urls+=("$url"); fi
done <<<"$repos"

# An empty answer would otherwise wipe the list.
((${#items[@]})) || die "no Pages projects found, refusing to overwrite"
grep -q 'projects:start' index.html && grep -q 'projects:end' index.html || die "index.html lacks projects markers"

urlset() {
  echo '<?xml version="1.0" encoding="UTF-8"?>'
  echo '<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">'
  # ${urls[@]+...}: bash before 4.4 errors on an empty array under set -u
  for u in "$SITE/" "$SITE/llms.txt" ${urls[@]+"${urls[@]}"}; do echo "  <url><loc>$u</loc></url>"; done
  echo '</urlset>'
}
if ((${#subs[@]})); then
  urlset >sitemap-pages.xml
  {
    echo '<?xml version="1.0" encoding="UTF-8"?>'
    echo '<sitemapindex xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">'
    for s in "$SITE/sitemap-pages.xml" "${subs[@]}"; do echo "  <sitemap><loc>$s</loc></sitemap>"; done
    echo '</sitemapindex>'
  } >sitemap.xml
else
  urlset >sitemap.xml
  rm -f sitemap-pages.xml
fi

BLOCK=$(printf '%s\n' "${items[@]}") awk '
  /projects:start/ { print; print ENVIRON["BLOCK"]; skip = 1; next }
  /projects:end/   { skip = 0 }
  !skip' index.html >index.html.tmp
mv index.html.tmp index.html

# https://llmstxt.org
{
  echo "# Swayam's projects"
  echo
  echo "> Live project pages by Swayam, a cybersecurity and backend developer: Go systems tools, MCP servers, simulations and web apps."
  echo
  echo "- Portfolio: https://www.swayam.li"
  echo "- GitHub: https://github.com/swayam5342"
  echo
  echo "## Projects"
  echo
  printf '%s\n' "${llms[@]}"
} >llms.txt
echo "sitemap: $((${#urls[@]} + 2)) urls, ${#subs[@]} project sitemaps; projects listed: ${#items[@]}"
