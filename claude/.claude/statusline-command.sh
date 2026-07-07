#!/bin/sh
input=$(cat)

# ANSI colors (robbyrussell theme palette)
CYAN='\033[0;36m'
BOLD_BLUE='\033[1;34m'
RED='\033[0;31m'
YELLOW='\033[0;33m'
BOLD_GREEN='\033[1;32m'
GREEN='\033[0;32m'
DIM='\033[0;90m'
RESET='\033[0m'

# Render a 10-cell progress bar for a 0-100 value. Filled cells are
# coloured by level (green < 70, yellow < 90, red otherwise); empty cells
# are dim. Emits real ANSI bytes so callers can print it with %s.
make_bar() {
  pct=$1
  width=10
  filled=$(awk "BEGIN{f=int(($pct/100*$width)+0.5); if(f>$width)f=$width; if(f<0)f=0; print f}")
  if [ "$(awk "BEGIN{print ($pct<70)}")" = 1 ]; then color="$GREEN"
  elif [ "$(awk "BEGIN{print ($pct<90)}")" = 1 ]; then color="$YELLOW"
  else color="$RED"; fi
  bar=""
  i=0
  while [ "$i" -lt "$filled" ]; do bar="${bar}█"; i=$((i + 1)); done
  rest=""
  while [ "$i" -lt "$width" ]; do rest="${rest}░"; i=$((i + 1)); done
  printf "${color}%s${DIM}%s${RESET}" "$bar" "$rest"
}

# Parse the JSON Claude Code pipes in on stdin. Uses node (always present
# in this project) instead of jq, which isn't installed. Emits seven
# newline-separated fields: cwd, ctx used%, ctx remaining%,
# 5h%, 5h resets_at (epoch s), 7d%, 7d resets_at (epoch s).
fields=$(printf '%s' "$input" | node -e '
let s="";process.stdin.on("data",d=>s+=d);process.stdin.on("end",()=>{
  let j={};try{j=JSON.parse(s)}catch(e){}
  const g=(o,...k)=>k.reduce((a,c)=>(a&&a[c]!=null)?a[c]:undefined,o);
  const v=x=>x==null?"":String(x);
  const cwd=g(j,"workspace","current_dir")||g(j,"cwd")||"";
  process.stdout.write([
    cwd,
    v(g(j,"context_window","used_percentage")),
    v(g(j,"context_window","remaining_percentage")),
    v(g(j,"rate_limits","five_hour","used_percentage")),
    v(g(j,"rate_limits","five_hour","resets_at")),
    v(g(j,"rate_limits","seven_day","used_percentage")),
    v(g(j,"rate_limits","seven_day","resets_at")),
  ].join("\n"));
});' 2>/dev/null)

# Read the seven fields line by line (paths have no newlines).
cwd=$(printf '%s' "$fields" | sed -n '1p')
used=$(printf '%s' "$fields" | sed -n '2p')
remaining=$(printf '%s' "$fields" | sed -n '3p')
five=$(printf '%s' "$fields" | sed -n '4p')
five_resets=$(printf '%s' "$fields" | sed -n '5p')
week=$(printf '%s' "$fields" | sed -n '6p')
week_resets=$(printf '%s' "$fields" | sed -n '7p')

# Given a Unix epoch seconds value, compute a compact human-friendly
# duration string for the time remaining until that moment.
# Outputs nothing if the value is empty, zero, or in the past.
fmt_remaining() {
  epoch=$1
  [ -z "$epoch" ] && return
  node -e "
    const now=Math.floor(Date.now()/1000);
    const diff=$epoch - now;
    if(diff<=0){process.exit(0);}
    const d=Math.floor(diff/86400);
    const h=Math.floor((diff%86400)/3600);
    const m=Math.floor((diff%3600)/60);
    if(d>0)      process.stdout.write(d+'d'+h+'h');
    else if(h>0) process.stdout.write(h+'h'+m+'m');
    else         process.stdout.write(m+'m');
  " 2>/dev/null
}

basename_cwd=$(basename "$cwd" 2>/dev/null)

# Git branch and dirty state from cwd
git_segment=""
if command -v git >/dev/null 2>&1 && [ -n "$cwd" ]; then
  branch=$(git -C "$cwd" --no-optional-locks symbolic-ref --short HEAD 2>/dev/null)
  if [ -n "$branch" ]; then
    dirty=$(git -C "$cwd" --no-optional-locks status --porcelain 2>/dev/null)
    if [ -n "$dirty" ]; then
      git_segment=$(printf "${BOLD_BLUE}git:(${RED}%s${BOLD_BLUE}) ${YELLOW}✗${RESET}" "$branch")
    else
      git_segment=$(printf "${BOLD_BLUE}git:(${RED}%s${BOLD_BLUE})${RESET}" "$branch")
    fi
  fi
fi

# Arrow + cwd + git
ps1_part=$(printf "${BOLD_GREEN}➜${RESET}  ${CYAN}%s${RESET}" "$basename_cwd")
if [ -n "$git_segment" ]; then
  ps1_part="$ps1_part  $git_segment"
fi

# --- Context + rate-limit segment ---
ctx_part=""
if [ -n "$used" ]; then
  ctx_part="ctx $(make_bar "$used") $(printf '%.0f' "$used")%"
fi

if [ -n "$five" ]; then
  [ -n "$ctx_part" ] && ctx_part="$ctx_part  |  "
  ctx_part="${ctx_part}5h $(make_bar "$five") $(printf '%.0f' "$five")%"
  five_left=$(fmt_remaining "$five_resets")
  [ -n "$five_left" ] && ctx_part="${ctx_part}$(printf " ${DIM}· %s left${RESET}" "$five_left")"
fi

if [ -n "$week" ]; then
  [ -n "$ctx_part" ] && ctx_part="$ctx_part  |  "
  ctx_part="${ctx_part}7d $(make_bar "$week") $(printf '%.0f' "$week")%"
  week_left=$(fmt_remaining "$week_resets")
  [ -n "$week_left" ] && ctx_part="${ctx_part}$(printf " ${DIM}· %s left${RESET}" "$week_left")"
fi

# --- Combine ---
if [ -n "$ctx_part" ]; then
  printf "%b  |  %s\n" "$ps1_part" "$ctx_part"
else
  printf "%b\n" "$ps1_part"
fi
