# You can put files here to add functionality separated per file, which
# will be ignored by git.
# Files on the custom/ directory will be automatically loaded by the init
# script, in alphabetical order.

# For example: add yourself some shortcuts to projects you often work on.
#
# brainstormr=~/Projects/development/planetargon/brainstormr
# cd $brainstormr
#
#
alias bej="bundle exec jekyll"
alias bejs="bundle exec jekyll serve --config _config.yml,_config_development.yml"
alias mediaall="aws s3 sync --profile grange85 --size-only --delete --exclude '.sass-cache' --exclude '*.comments/*' /media/raid1/DATA/ahfow/media/ s3://media-new.fullofwishes.co.uk"
alias mediag500="aws s3 sync --profile grange85 --size-only --delete --exclude '.sass-cache' --exclude '*.comments/*' /media/raid1/DATA/ahfow/media/01-galaxie_500/ s3://media-new.fullofwishes.co.uk/01-galaxie_500"
alias medialuna="aws s3 sync --profile grange85 --size-only --delete --exclude '.sass-cache' --exclude '*.comments/*' /media/raid1/DATA/ahfow/media/02-luna/ s3://media-new.fullofwishes.co.uk/02-luna"
alias mediadan="aws s3 sync --profile grange85 --size-only --delete --exclude '.sass-cache' --exclude '*.comments/*' /media/raid1/DATA/ahfow/media/03-damon_and_naomi s3://media-new.fullofwishes.co.uk/03-damon_and_naomi"
alias gpup="GPHOTOS_CLI_TOKENSTORE_KEY='when will you come home?' /home/andy/bin/gphotos-uploader-cli push"
alias g85all="aws s3 sync --profile grange85 --size-only --delete --exclude '.sass-cache' /home/andy/repos/grange85-media-cdn/ s3://cdn.grange85.co.uk"
alias moonshot="gnome-terminal --tab-with-profile=moonshot"
# alias python="python3"

alias cls='clear'
alias hg='history | grep -i'
alias fx='find . -type f -not -path '\''./.git/*'\'' | sed -n '\''s/..*\.//p'\'' | sort | uniq -c'
egrep='grep -E --color=auto --exclude-dir={.bzr,CVS,.git,.hg,.svn,.idea,.tox,vendor}'
fgrep='grep -F --color=auto --exclude-dir={.bzr,CVS,.git,.hg,.svn,.idea,.tox,vendor}'
grep='grep --color=auto --exclude-dir={.bzr,CVS,.git,.hg,.svn,.idea,.tox,vendor}'

function search_mfow {
	aws s3 ls --profile grange85  s3://media-new.fullofwishes.co.uk --recursive | cut -c 32- | egrep -i $1 | sed 's_^_https://media.fullofwishes.co.uk/_'
}

function mrc {
	convert $1 -resize 1280x1280 ~/ahfow-data/media/00-misc/my-record-collection/$2	
}

function create_issue {
	gh issue create --repo grange85/ahfow-www-comments --title "$1" --body "### [View post](https://www.fullofwishes.co.uk$2)  
$3"
}
alias sshm='ssh -t 192.168.1.150 screen -Rdf'
alias ssht='ssh -t 192.168.1.52 screen -Rdf'

viewmd() {
    local src html
    src="$(realpath "$1")" || return 1
    html="/tmp/$(basename "${src%.*}").html"

    pandoc "$src" -s --metadata title="$(basename "$src")" -o "$html" || return 1

    # only open a new tab if one isn't already open on this file
    if ! pgrep -f "firefox.*${html}" >/dev/null 2>&1; then
        (xdg-open "$html" &disown) >/dev/null 2>&1
    fi
}

bw-dedupe() {
  emulate -L zsh
  setopt local_options pipe_fail

  local mode="${1:-dupes}"
  if [[ "$mode" != "dupes" && "$mode" != "all" && "$mode" != "unfiled" ]]; then
    echo "Usage: bw-dedupe [dupes|all|unfiled]"
    return 1
  fi

  local tmp_vault selected_ids bw_status session
  tmp_vault="$(mktemp /dev/shm/bw_vault.XXXXXX.json)" || return 1
  chmod 600 "$tmp_vault"

  TRAPEXIT() {
    if (( ZSH_SUBSHELL == 0 )); then
      [[ -n "$tmp_vault" && -f "$tmp_vault" ]] && rm -f "$tmp_vault"
      unset BW_SESSION session
      bw lock >/dev/null 2>&1
      echo "Vault locked and RAM cache wiped."
    fi
  }

  bw_status="$(bw status | jq -r '.status')"
  if [[ "$bw_status" == "unauthenticated" ]]; then
    echo "Bitwarden CLI is logged out. Run 'bw login' first."
    return 1
  elif [[ "$bw_status" == "unlocked" && -n "$BW_SESSION" ]]; then
    session="$BW_SESSION"
  else
    session="$(bw unlock --raw)" || return 1
    export BW_SESSION="$session"
  fi

  echo "Syncing vault (mode: $mode)..."
  bw sync --session "$session" >/dev/null || return 1
  bw list items --session "$session" > "$tmp_vault" || return 1

  selected_ids=$(jq -r --arg mode "$mode" '
    def item_type:
      if . == 1 then "Login"
      elif . == 2 then "Note"
      elif . == 3 then "Card"
      elif . == 4 then "ID"
      else "Other" end;

    def norm_host:
      ascii_downcase
      | sub("^https?://"; "")
      | sub("^www\\."; "")
      | split("/")[0]
      | split(":")[0];

    . as $all
    | (
        if $mode == "all" then
          $all
        elif $mode == "unfiled" then
          [$all[] | select(.folderId == null)]
        else
          # mode == "dupes" (normalized host or lowercased name)
          [$all[] | select(.type == 1)] as $logins
          | ($logins
             | group_by(.name | ascii_downcase)
             | map({key: (.[0].name | ascii_downcase), value: length})
             | from_entries) as $name_counts
          | ([$logins[].login.uris[]?.uri | select(. != null and . != "") | norm_host | select(. != "")]
             | group_by(.)
             | map({key: .[0], value: length})
             | from_entries) as $host_counts
          | $logins
          | map(select(
              ($name_counts[(.name | ascii_downcase)] // 0) > 1
              or
              ([.login.uris[]?.uri | select(. != null and . != "") | norm_host | $host_counts[.] // 0] | any(. > 1))
            ))
        end
      )
    | sort_by((.name | ascii_downcase), .revisionDate)
    | .[]
    | [
        .id,
        "[\(.type | item_type)] \(.name)",
        (.login.username // "-"),
        (.login.uris[0].uri // "-"),
        (.revisionDate | split("T")[0])
      ]
    | @tsv
  ' "$tmp_vault" | fzf -m \
    --delimiter=$'\t' \
    --with-nth=2,3,4,5 \
    --header="MODE: $mode | TAB: mark for trash | ENTER: confirm | ESC/CTRL-C: abort" \
    --preview="jq -C --arg id {1} '.[] | select(.id == \$id) | {name, type, folderId, revisionDate, username: .login.username, password: .login.password, totp: .login.totp, uris: [.login.uris[]?.uri], notes}' '$tmp_vault'" \
    --preview-window=right:50%:wrap \
    | cut -f1)

  if [[ -z "$selected_ids" ]]; then
    echo "No items selected."
    return 0
  fi

  echo "\nMarked for Trash:"
  printf '%s\n' "$selected_ids" | while IFS= read -r id; do
    jq -r --arg id "$id" '.[] | select(.id == $id) | "  - \(.name) (\(.login.username // "no-user"))"' "$tmp_vault"
  done

  read -q "REPLY?Move these items to Bitwarden Trash? [y/N] "
  echo ""
  if [[ "$REPLY" =~ ^[Yy]$ ]]; then
    printf '%s\n' "$selected_ids" | while IFS= read -r id; do
      bw delete item "$id" --session "$session" >/dev/null && echo "Trashed: $id"
    done
    bw sync --session "$session" >/dev/null
  else
    echo "Aborted—no items deleted."
  fi
}
bw-move() {
  emulate -L zsh
  setopt local_options pipe_fail

  local mode="${1:-unfiled}"
  if [[ "$mode" != "unfiled" && "$mode" != "all" ]]; then
    echo "Usage: bw-move [unfiled|all]"
    return 1
  fi

  local tmp_vault tmp_folders selected_ids folder_choice target_id target_name bw_status session
  tmp_vault="$(mktemp /dev/shm/bw_vault.XXXXXX.json)" || return 1
  tmp_folders="$(mktemp /dev/shm/bw_folders.XXXXXX.json)" || { rm -f "$tmp_vault"; return 1; }
  chmod 600 "$tmp_vault" "$tmp_folders"

  # Guaranteed RAM wipe and vault lock only when parent function exits
  TRAPEXIT() {
    if (( ZSH_SUBSHELL == 0 )); then
      [[ -n "$tmp_vault" && -f "$tmp_vault" ]] && rm -f "$tmp_vault"
      [[ -n "$tmp_folders" && -f "$tmp_folders" ]] && rm -f "$tmp_folders"
      unset BW_SESSION session
      bw lock >/dev/null 2>&1
      echo "Vault locked and RAM cache wiped."
    fi
  }

  bw_status="$(bw status | jq -r '.status')"
  if [[ "$bw_status" == "unauthenticated" ]]; then
    echo "Bitwarden CLI is logged out. Run 'bw login' first."
    return 1
  elif [[ "$bw_status" == "unlocked" && -n "$BW_SESSION" ]]; then
    session="$BW_SESSION"
  else
    session="$(bw unlock --raw)" || return 1
    export BW_SESSION="$session"
  fi

  echo "Syncing vault (mode: $mode)..."
  bw sync --session "$session" >/dev/null || return 1
  bw list items --session "$session" > "$tmp_vault" || return 1
  bw list folders --session "$session" > "$tmp_folders" || return 1

  # Step 1: Multi-select items in fzf (showing current folder name)
  selected_ids=$(jq -r --arg mode "$mode" --slurpfile folders "$tmp_folders" '
    def item_type:
      if . == 1 then "Login"
      elif . == 2 then "Note"
      elif . == 3 then "Card"
      elif . == 4 then "ID"
      else "Other" end;

    ($folders[0] | map({key: .id, value: .name}) | from_entries) as $folder_map
    | (if $mode == "unfiled" then [.[] | select(.folderId == null)] else . end)
    | sort_by((.name | ascii_downcase), .revisionDate)
    | .[]
    | [
        .id,
        "[\(.type | item_type)] \(.name)",
        ($folder_map[.folderId // ""] // "No Folder"),
        (.login.username // "-"),
        (.login.uris[0].uri // "-")
      ]
    | @tsv
  ' "$tmp_vault" | fzf -m \
    --delimiter=$'\t' \
    --with-nth=2,3,4,5 \
    --header="STEP 1: TAB to mark items to move | ENTER: choose destination folder" \
    --preview="jq -C --arg id {1} --slurpfile folders '$tmp_folders' '
      (\$folders[0] | map({key: .id, value: .name}) | from_entries) as \$fmap
      | .[] | select(.id == \$id)
      | {name, folder: (\$fmap[.folderId // \"\"] // \"No Folder\"), revisionDate, username: .login.username, uris: [.login.uris[]?.uri], notes}
    ' '$tmp_vault'" \
    --preview-window=right:50%:wrap \
    | cut -f1)

  if [[ -z "$selected_ids" ]]; then
    echo "No items selected."
    return 0
  fi

  # Step 2: Pick destination folder in fzf
  folder_choice=$(jq -r '
    .[] | select(.id != null) | "\(.id)\t\(.name)"
  ' "$tmp_folders" | fzf \
    --delimiter=$'\t' \
    --with-nth=2 \
    --height=40% \
    --layout=reverse \
    --border \
    --header="STEP 2: Select destination folder (ESC to abort)")

  if [[ -z "$folder_choice" ]]; then
    echo "No destination folder chosen—aborted."
    return 0
  fi

  target_id="${folder_choice%%$'\t'*}"
  target_name="${folder_choice#*$'\t'}"

  echo "\nMoving items to '$target_name':"
  printf '%s\n' "$selected_ids" | while IFS= read -r id; do
    jq -r --arg id "$id" '.[] | select(.id == $id) | "  - \(.name) (\(.login.username // "no-user"))"' "$tmp_vault"
    jq -c --arg id "$id" --arg fid "$target_id" '
      .[] | select(.id == $id) | .folderId = $fid
    ' "$tmp_vault" \
      | bw encode \
      | bw edit item "$id" --session "$session" >/dev/null
  done

  bw sync --session "$session" >/dev/null
  echo "Done."
}
