OLD_PATH="/usr/share/docassemble/"
NEW_PATH="/app/"

find "$NEW_PATH" -type l | while read -r link; do
    target=$(readlink "$link")
    if [[ "$target" == "$OLD_PATH"* ]]; then
        new_target="${target/$OLD_PATH/$NEW_PATH}"
	the_dir=$(dirname $link)
	new_ref=$(realpath --relative-to=$the_dir $new_target)
        rm "$link"
        ln -s "$new_ref" "$link"
    fi
done
