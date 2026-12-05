#!/usr/bin/env bash
# Regenerates sitemap.xml and the Projects list in index.html from every repo with GitHub Pages.
# Needs: gh (authenticated, or GH_TOKEN set) and curl.
set -euo pipefail
cd "$(dirname "$0")/.."

OWNER=swayam5342
SITE=https://github.swayam.li
# The user site itself, and websitev2 (a copy of the portfolio whose canonical points to swayam.li).
EXCLUDE=" $OWNER.github.io websitev2 "

CURL=(curl -s --max-time 20)
curl -V | grep -q Schannel && CURL+=(--ssl-no-revoke) # Windows curl fails revocation checks on some networks

esc() { sed -e 's/&/\&amp;/g' -e 's/</\&lt;/g' -e 's/>/\&gt;/g' -e 's/"/\&quot;/g' <<<"$1"; }

urls=() subs=() items=() llms=()
while IFS=$'\t' read -r name desc; do
  [[ $EXCLUDE == *" $name "* ]] && continue
  # The Pages API needs Pages access on each repo, which GITHUB_TOKEN lacks; the github.io redirect gives the same final URL.
  read -r code url < <("${CURL[@]}" -IL -o /dev/null -w '%{http_code} %{url_effective}' "https://$OWNER.github.io/$name/") || true
  if [[ $code != 200 ]]; then echo "skipped $name: HTTP $code at $url" >&2; continue; fi
  items+=("    <li><a href=\"$url\">$(esc "${name//[-_]/ }")</a>${desc:+ <span>$(esc "$desc")</span>}</li>")
  llms+=("- [${name//[-_]/ }]($url)${desc:+: $desc}")
  [[ $url == "$SITE/"* ]] || continue # has its own custom domain: linked above, not in our sitemap
  # Use the project's own sitemap only if every <loc> is under its URL; Google drops cross-host entries.
  sm=$("${CURL[@]}" "${url}sitemap.xml" || true)
  if grep -q '<loc>' <<<"$sm" && ! grep -o '<loc>[^<]*' <<<"$sm" | grep -qvF "<loc>$url"; then
    subs+=("${url}sitemap.xml")
  else
    urls+=("$url")
  fi
done < <(gh api "users/$OWNER/repos" --paginate --jq '.[] | select(.has_pages) | [.name, (.description // "")] | @tsv' | LC_ALL=C sort -f)

# A failed gh call or network outage would otherwise wipe the list.
((${#items[@]})) || { echo "no Pages projects found, refusing to overwrite" >&2; exit 1; }
grep -q 'projects:start' index.html && grep -q 'projects:end' index.html || { echo "index.html lacks projects markers" >&2; exit 1; }

urlset() {
  echo '<?xml version="1.0" encoding="UTF-8"?>'
  echo '<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">'
  for u in "$SITE/" "$SITE/llms.txt" "${urls[@]}"; do echo "  <url><loc>$u</loc></url>"; done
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
