#!/bin/zsh
# Claude Code hook (SessionStart, Stop): saves the branch each session belongs to.
# Keeps the first branch, but a session that started on main takes the first
# branch it moves to in the same folder, since that's where the work happened.
# Reopening it from another folder (a worktree) is not a move.
local -r map=~/.claude/session-branches.tsv

# `claude_session_branch.zsh set <session id> <branch>`: overwrite, for sessions
# that build in a worktree while they stay in the main folder
if [[ $1 == set ]]; then
  touch $map
  ID=$2 perl -i -ne 'print unless /^\Q$ENV{ID}\E\t/' $map
  print -r -- "$2"$'\t'"$3" >> $map
  exit 0
fi

local -r input=$(cat)
local -r id=$(jq -r .session_id <<< $input)
local -r cwd=$(jq -r .cwd <<< $input)
local -r branch=$(git -C "$cwd" branch --show-current 2>/dev/null)
[[ -n $branch ]] || exit 0

touch $map
local -r saved=$(awk -F'\t' -v id=$id '$1 == id { print $2 }' $map)
local -r saved_cwd=$(awk -F'\t' -v id=$id '$1 == id { print $3 }' $map)
[[ $saved == $branch ]] && exit 0
[[ -z $saved ]] && { print -r -- "$id"$'\t'"$branch"$'\t'"$cwd" >> $map; exit 0 }
[[ $saved == main && $saved_cwd == $cwd ]] &&
  ID=$id BR=$branch perl -i -pe 's/^\Q$ENV{ID}\E\tmain\t/$ENV{ID}\t$ENV{BR}\t/' $map
exit 0
