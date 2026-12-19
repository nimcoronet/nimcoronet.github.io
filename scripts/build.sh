#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."

if [[ -z "${GH_TOKEN:-}" ]]; then
  GH_TOKEN="$(gh auth token)"
  export GH_TOKEN
fi

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

org="nimcoronet"
site_repo="nimcoronet.github.io"

gh api --paginate "orgs/${org}/repos?type=public&per_page=100" > "$tmp/repos.json"

jq -s '
  (add // [])
  | map(select(.name != "'"$site_repo"'"))
  | sort_by([-(.stargazers_count // 0), (.name // "")])
' "$tmp/repos.json" > "$tmp/clean.json"

jq '
  map({
    name,
    description: (.description // ""),
    url: .html_url,
    homepage: (.homepage // ""),
    language: (.language // ""),
    stars: (.stargazers_count // 0)
  })
' "$tmp/clean.json" > "$tmp/repos.out.json"

jq -r '
  map(
    "<li>" +
    (if .archived then "<span class=\"badge\">archived</span> " else "" end) +
    "<a href=\"" + (.html_url | @html) + "\"><strong>" + (.name | @html) + "</strong></a>" +
    (if (.description // "") != "" then
      "<p class=\"desc\">" + (.description | @html) + "</p>"
    else "" end) +
    "<p class=\"meta\">" +
    (if (.language // "") != "" then
      "<span class=\"lang\">" + (.language | @html) + "</span> · "
    else "" end) +
    "<span class=\"stars\">★ " + ((.stargazers_count // 0) | tostring) + "</span>" +
    (if (.homepage // "") != "" then
      " · <a href=\"" + (.homepage | @html) + "\">website</a>"
    else "" end) +
    "</p></li>"
  )
  | join("\n")
' "$tmp/clean.json" > "$tmp/repos.html"

updated="$(date -u +%Y-%m-%d)"

mkdir -p _site
cp "$tmp/repos.out.json" _site/repos.json

jq -rn \
  --rawfile tmpl template.html \
  --rawfile repos "$tmp/repos.html" \
  --arg updated "$updated" '
    $tmpl
    | split("<!-- REPOS -->") | join($repos)
    | split("<!-- UPDATED -->") | join($updated)
  ' > _site/index.html
