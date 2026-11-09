#!/bin/zsh
# Helper for the cmd+o Claude session opener (claude.sh). fzf calls it back to list, delete and filter.
# Reads CCP_DIR and CCP_BRANCH from the env that it exports.

zmodload zsh/stat zsh/datetime

readonly self=${0:A}

ago() {
  local -i secs=$(( EPOCHSECONDS - $1 ))
  if   (( secs < 3600 ));  then print -r -- "$(( secs / 60 ))m ago"
  elif (( secs < 86400 )); then print -r -- "$(( secs / 3600 ))h ago"
  else                          print -r -- "$(( secs / 86400 ))d ago"
  fi
}

# One NUL-ended entry per session, newest first:
# path <TAB> title <NL> last opened · branch
list() {
  local -r only_branch=$1
  local -a files=("$CCP_DIR"/*.jsonl(.Nom))
  (( $#files )) || return 0

  # One perl pass over every file; macOS grep is 20x slower on big transcripts.
  # Per file: last /rename (customTitle) beats last generated title (aiTitle),
  # else my last typed prompt. The branch is the saved one when the hook saved
  # it, else the last one the session was on, and the branch filter then keeps
  # every session that was on it at any point.
  local -A title branch
  local file name br
  while IFS=$'\t' read -r file name br; do
    title[$file]=$name
    branch[$file]=$br
  done < <(ONLY="$only_branch" perl -ne '
    BEGIN {
      # Saved by claude_session_branch.zsh: the branch each session belongs to
      if (open my $m, "<", "$ENV{HOME}/.claude/session-branches.tsv") {
        while (<$m>) { chomp; my ($id, $b) = split /\t/; $home{$id} = $b }
      }
    }
    $f = $ARGV;
    $ai{$f} = $1 while /"aiTitle":"([^"]*)"/g;
    $ct{$f} = $1 while /"customTitle":"([^"]*)"/g;
    $pr{$f} = $1 while /"role":"user","content":"([^"<][^"]{0,100})/g;
    while (/"gitBranch":"([^"]*)"/g) { $br{$f} = $1; $on{$f} = 1 if $1 eq $ENV{ONLY} }
    END {
      for $f (keys %br, keys %pr, keys %ai, keys %ct) {
        ($id = $f) =~ s{.*/|\.jsonl$}{}g;
        $b = $home{$id} // $br{$f};
        $match = exists $home{$id} ? $b eq $ENV{ONLY} : $on{$f};
        next if $seen{$f}++ or ($ENV{ONLY} ne "" and !$match);
        ($t = $ct{$f} // $ai{$f} // $pr{$f}) =~ s/\\n/ /g;
        print "$f\t$t\t$b\n";
      }
    }' -- $files)

  local -a stats
  local when
  for file in $files; do
    name=${title[$file]}
    [[ -n $name ]] || continue
    zstat -A stats +mtime "$file"
    when=$(ago $stats[1])
    # Outside a git repo the branch tells nothing
    [[ -n $CCP_BRANCH ]] && when+=" · ${branch[$file]:--}"
    printf '%s\t%s\n\e[2m%s\e[0m\0' "$file" "$name" "$when"
  done
}

reload_action() {
  local filter=
  [[ $FZF_PROMPT == branch* ]] && filter=$CCP_BRANCH
  print -r -- "reload-sync(${(q)self} list ${(q)filter})${1:+$1}"
}

# My prompts in a session, newest first, for the Tab preview
prompts() {
  jq -rn '[inputs
    | select(.type == "user" and (.isMeta | not))
    | .message.content
    | if type == "string" then . else (map(select(.type == "text") | .text) | join("\n")) end
    | select(length > 0 and (startswith("<") | not))]
    | reverse[]
    | "\u001b[1;36m›\u001b[0m " + . + "\n"' -- "${1%%$'\t'*}"
}

case $1 in
  list) list "$2" ;;
  prompts) prompts "$2" ;;
  delete)
    local file=${2%%$'\t'*}
    rm -f "$file"
    rm -rf "${file%.jsonl}"
    # Same index lands on the item below; fzf clamps it at the end of the list
    reload_action "+pos($(( FZF_POS > 1 && FZF_POS == FZF_TOTAL_COUNT ? FZF_POS - 1 : FZF_POS )))"
    ;;
  toggle)
    if [[ $FZF_PROMPT == branch* ]]; then
      FZF_PROMPT='all'
      print -r -- "change-prompt(all > )+$(reload_action)"
    else
      FZF_PROMPT='branch'
      print -r -- "change-prompt(branch: $CCP_BRANCH > )+$(reload_action)"
    fi
    ;;
esac
