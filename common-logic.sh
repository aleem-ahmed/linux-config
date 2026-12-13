gall()
{
	git add .
	git commit -m "$*"
	git push
}

colors()
{
	for x in {0..8}; do
		for i in {30..37}; do
			for a in {40..47}; do
				echo -ne "\e[$x;$i;$a""m\\\e[$x;$i;$a""m\e[0;37;40m "
			done

			echo
		done
	done
}

zipgit()
{
	local dir="${1%/}"

	zip -r "$dir.zip" "$dir" -x "$dir/target/*" "$dir/.git/*" "$dir/.env" "$dir/node_modules/*"
}

hardhatdeploy()
{
	npx hardhat run --network "$1" scripts/deploy.js
}

grepb()
{
	git branch -r | grep -- "$1"
}

# Lists files that contain both patterns
grep2()
{
	grep -rlZ --exclude-dir=.git -e "$1" . | xargs -0 -r grep -l -e "$2"
}
