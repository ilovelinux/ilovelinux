#!/usr/bin/env bash
# Update the profile sections of README.md from ilovelinux.dev/profile.json.
#
# Only the content between <!--START_SECTION:profile--> and
# <!--END_SECTION:profile--> is replaced. The Recent Activity section and its
# markers stay untouched for jamesgeorge007/github-activity-readme.
#
# Requires curl and jq.

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PROFILE_URL="https://ilovelinux.dev/profile.json"
README_PATH="$ROOT/README.md"
START_MARKER='<!--START_SECTION:profile-->'
END_MARKER='<!--END_SECTION:profile-->'

profile_json=$(curl -fsSL --retry 2 --connect-timeout 10 --max-time 30 "$PROFILE_URL")

jq_run() {
  jq -r "$@" <<<"$profile_json"
}

name=$(jq_run '.person.name')
handle=$(jq_run '.person.handle')
tagline=$(jq_run '.person.tagline')
location=$(jq_run '.person.location')

links=$(jq_run '
  [
    "[Website](\(.site.url))",
    (.links.menu[] | "[\(.name)](\(.url))")
  ] | join(" · ")
')

socials=$(jq_run '
  [(.links.socials[] | "[\(.title)](\(.url))")] | join(" · ")
')

maintained=$(jq_run '
  .maintained[] | "- [**\(.name)**](\(.url)): \(.description)"
')

sponsors=$(jq_run '
  .sponsors | map("[\(.name)](\(.url))") | join(" or ")
')

posts=$(jq_run '
  def format_date: strptime("%Y-%m-%dT%H:%M:%S%z") | strftime("%B %-d, %Y");
  .posts[:3] as $posts
  | select($posts | length > 0)
  | "## :memo: Latest posts\n\n"
    + ($posts | map("- [\(.title)](\(.url)) - \(.date | format_date)") | join("\n"))
')

now=$(date +%s)
talks=$(jq_run --argjson now "$now" '
  def format_time: strptime("%Y-%m-%dT%H:%M:%S%z") | mktime;
  def event_line($talk):
    "- \(.conference.emoji) [\(.title)](\($talk.url)) @ [\(.conference.name)](\(.conference.url)), \(.conference.city)"
    + ([
        (select(.sessionUrl != "") | " · [Session](\(.sessionUrl))"),
        (select(.slides.url != null) | " · [Slides](\(.slides.url))")
      ] | join(""));

  . as $profile
  | ($profile.links.menu[] | select(.name == "Talks") | .url) as $talks_url
  | [
      $profile.talks[] as $talk
      | $talk.events[]
      | { at: (.startsAt | format_time), line: event_line($talk) }
    ] as $events
  | [
      ($events | map(select(.at > $now)) | min_by(.at) | select(. != null)
        | "## :calendar: Next talk\n\n\(.line)"),
      ($events | map(select(.at <= $now)) | max_by(.at) | select(. != null)
        | "## :walking: Latest talk\n\n\(.line)")
    ] as $blocks
  | ($blocks | join("\n\n")) as $body
  | select($body != "")
  | "\($body)\n\n[**See all! :eyes:**](\($talks_url))"
')

rendered=$(cat -s <<EOF
**$name** (*@$handle*) · $tagline

Based in $location. I design software for a living and spend most of my
spare time contributing to open source: maintaining projects, reviewing
contributions, and helping newcomers get started.

$links

## :hammer_and_wrench: What I maintain

$maintained

$talks

$posts

## :heart: Sponsor

If you find my work useful, you can sponsor me on $sponsors. :smile:

## :link: Elsewhere

$socials
EOF
)

readme=$(cat "$README_PATH"; printf x)
readme=${readme%x}
prefix=${readme%%"$START_MARKER"*}
rest=${readme#*"$START_MARKER"}
suffix=${rest#*"$END_MARKER"}
printf '%s' "${prefix}${START_MARKER}"$'\n\n'"${rendered}"$'\n\n'"${END_MARKER}${suffix}" > "$README_PATH"
