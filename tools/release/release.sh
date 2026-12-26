#!/usr/bin/env bash
# Make a release: export Linux, Windows and Web builds, publish a GitHub Release with the
# Linux/Windows zips, and deploy the Web build to GitHub Pages (the gh-pages branch).
#
#   tools/release/release.sh 0.2.0              # from the repo root, on a clean main
#   tools/release/release.sh 0.2.0 --skip-tests
#
# Runs locally (not in CI) because the music, the Ink Yugo font and a few other assets are
# not in git, and the builds include them.
set -euo pipefail

VERSION="${1:-}"
SKIP_TESTS="${2:-}"
if [[ ! "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
	echo "usage: $0 <version, e.g. 0.2.0> [--skip-tests]" >&2
	exit 1
fi
TAG="v$VERSION"
ROOT="$(git rev-parse --show-toplevel)"
cd "$ROOT"
GAME=super-mms-bros
BUILD="$ROOT/build"
REPO="$(gh repo view --json nameWithOwner -q .nameWithOwner)"

step() { printf '\n\033[1;33m== %s\033[0m\n' "$*"; }
die() { echo "error: $*" >&2; exit 1; }

step "Checks"
[[ "$(git branch --show-current)" == main ]] || die "not on main"
[[ -z "$(git status --porcelain)" ]] || die "working tree not clean: commit or stash first"
git rev-parse -q --verify "refs/tags/$TAG" >/dev/null && die "tag $TAG already exists"
for f in assets/music/menu.ogg assets/fonts/ink_yugo.otf assets/sfx/menu_confirm.wav \
		assets/fighters/slot_06/menacing.png; do
	[[ -e "$GAME/$f" ]] || die "$GAME/$f is missing (it's not in git; copy it in first)"
done
[[ -d "$HOME/.local/share/godot/export_templates/$(godot --version | cut -d. -f1-4)" ]] ||
	die "Godot export templates not installed (Editor > Manage Export Templates)"

step "Version $VERSION"
if ! grep -q "^config/version=\"$VERSION\"" "$GAME/project.godot"; then
	sed -i "s|^config/version=.*|config/version=\"$VERSION\"|" "$GAME/project.godot"
	git commit -qm "Release $TAG" -- "$GAME/project.godot"
fi

godot --headless --path "$GAME" --import >/dev/null 2>&1
if [[ "$SKIP_TESTS" != "--skip-tests" ]]; then
	step "Tests"
	godot --headless --path "$GAME" -s res://addons/gut/gut_cmdln.gd > "$BUILD.test.log" 2>&1 ||
		die "tests failed (see $BUILD.test.log)"
	rm -f "$BUILD.test.log"
fi

step "Export"
rm -rf "$BUILD"
mkdir -p "$BUILD/linux" "$BUILD/windows" "$BUILD/web" "$BUILD/dist"
for preset in Linux Windows Web; do
	godot --headless --path "$GAME" --export-release "$preset" > "$BUILD/export-$preset.log" 2>&1 ||
		die "export $preset failed (see $BUILD/export-$preset.log)"
done
(cd "$BUILD/linux" && zip -q "$BUILD/dist/SuperMMSBros-$TAG-linux.zip" SuperMMSBros.x86_64)
(cd "$BUILD/windows" && zip -q "$BUILD/dist/SuperMMSBros-$TAG-windows.zip" SuperMMSBros.exe)

step "Web site"
SITE="$BUILD/site"
mkdir -p "$SITE"
cp -r "$BUILD/web/." "$SITE/"
cp "$GAME/assets/fonts/PressStart2P-Regular.ttf" "$SITE/"
sed -e "s|{{VERSION}}|$VERSION|g" -e "s|{{REPO}}|$REPO|g" tools/release/site/index.html > "$SITE/index.html"
touch "$SITE/.nojekyll"

step "GitHub Release $TAG"
git tag -a "$TAG" -m "Super MMS Bros $TAG"
git push -q origin main "$TAG"
gh release create "$TAG" "$BUILD"/dist/*.zip --title "Super MMS Bros $TAG" --generate-notes \
	--notes "Play in the browser: https://${REPO%%/*}.github.io/${REPO#*/}/" >/dev/null

step "GitHub Pages"
# gh-pages holds only the latest build: one fresh commit, force-pushed (keeps the repo small).
(
	cd "$SITE"
	git init -q -b gh-pages
	git add -A
	git -c user.name="$(git -C "$ROOT" config user.name)" \
		-c user.email="$(git -C "$ROOT" config user.email)" commit -qm "Web build $TAG"
	git push -qf "$(git -C "$ROOT" remote get-url origin)" gh-pages
	rm -rf .git
)
# Point Pages at gh-pages: create the site, or (it exists already) update its source.
gh api -X POST "repos/$REPO/pages" -f "source[branch]=gh-pages" -f "source[path]=/" >/dev/null 2>&1 ||
	gh api -X PUT "repos/$REPO/pages" -f "source[branch]=gh-pages" -f "source[path]=/" >/dev/null

step "Done"
echo "Release: https://github.com/$REPO/releases/tag/$TAG"
echo "Web:     https://${REPO%%/*}.github.io/${REPO#*/}/ (live in a minute or two)"
