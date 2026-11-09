#!/bin/zsh
# Claude Code hook (SessionStart, Stop): saves the branch each session belongs to.
# Keeps the first branch, but a session that started on main takes the first
# branch it moves to, since that's where the work happened.
local -r map=~/.claude/session-branches.tsv
local -r input=$(cat)
local -r id=$(jq -r .session_id <<< $input)
local -r branch=$(git -C "$(jq -r .cwd <<< $input)" branch --show-current 2>/dev/null)
[[ -n $branch ]] || exit 0

touch $map
local -r saved=$(awk -F'\t' -v id=$id '$1 == id { print $2 }' $map)
[[ $saved == $branch ]] && exit 0
[[ -z $saved ]] && { print -r -- "$id"$'\t'"$branch" >> $map; exit 0 }
[[ $saved == main ]] && ID=$id BR=$branch perl -i -pe 's/^\Q$ENV{ID}\E\tmain$/$ENV{ID}\t$ENV{BR}/' $map
exit 0
