{ lib, ... }:
{
  flake.modules.homeManager.git =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      gitPr = pkgs.writeShellScriptBin "git-pr" ''
        title="$(git rev-parse --abbrev-ref HEAD)"
        cmd=(gh pr create --title "$title" --draft)

        if [ -f ".github/pull_request_template.md" ]; then
          cmd+=(--body-file .github/pull_request_template.md)
        fi

        "''${cmd[@]}"
      '';
      gitC = pkgs.writeShellScriptBin "git-c" ''
        git fetch --prune

        for branch in $(git for-each-ref --format='%(refname:short)' refs/heads/); do
          if echo "$branch" | grep -Eq '^(master|main|dev)$'; then
            continue
          fi

          if git branch --merged | grep -qE "^\s+$branch$"; then
            upstream=$(git for-each-ref --format='%(upstream:short)' "refs/heads/$branch")
            if [ -n "$upstream" ] && ! git show-ref --verify --quiet "refs/remotes/$upstream"; then
              echo "Deleting local branch '$branch' (upstream gone)"
              git branch -d "$branch"
            fi
          fi
        done

        git fsck
        git gc
        git prune
        git fsck
      '';
      gitUp = pkgs.writeShellScriptBin "git-up" ''
        set -o pipefail
        cleanup=false
        root=
        for arg in "$@"; do
          case "$arg" in
            --c) cleanup=true ;;
            *)
              if [[ -n "$root" || "$arg" == -* ]]; then
                echo "Usage: git up PATH [--c]" >&2
                exit 2
              fi
              root="$arg"
              ;;
          esac
        done

        if [[ -z "$root" || ! -d "$root" ]]; then
          echo "Usage: git up PATH [--c] (PATH must be a directory)" >&2
          exit 2
        fi
        root=$(cd -- "$root" && pwd -P) || exit 1

        update_repository() (
          cd -- "$1" || exit 1
          printf '\nUpdating %s\n' "$1"
          changes=$(git status --porcelain) || exit 1
          if [[ -n "$changes" ]]; then
            echo "Skipping repository with uncommitted changes."
            exit 0
          fi
          git fetch --all --prune || exit 1
          current=$(git symbolic-ref --quiet HEAD || true)
          result=0

          for branch in dev main master; do
            git show-ref --verify --quiet "refs/heads/$branch" || continue
            source=$(git for-each-ref --format='%(upstream)' "refs/heads/$branch")
            if [[ -z "$source" ]]; then
              source="refs/remotes/origin/$branch"
            fi
            if ! git show-ref --verify --quiet "$source"; then
              printf 'No remote branch for %s.\n' "$branch" >&2
              result=1
              continue
            fi
            printf 'Updating branch %s\n' "$branch"
            if git merge-base --is-ancestor "$source" "refs/heads/$branch"; then
              continue
            fi
            if [[ "$current" == "refs/heads/$branch" ]]; then
              git merge --ff-only "$source" || result=1
            else
              git fetch --no-tags . "$source:refs/heads/$branch" || result=1
            fi
          done

          if "$cleanup"; then
            git c || result=1
          fi
          exit "$result"
        )

        find "$root" -name .git -prune -print0 | {
          result=0
          while IFS= read -r -d "" git_dir; do
            update_repository "''${git_dir%/.git}" || result=1
          done
          exit "$result"
        }
      '';
      gitAttr = pkgs.writeShellScriptBin "git-attr" ''
        git archive --format=tar HEAD > latest.tar 
        tar -tvf latest.tar
        rm -rf latest.tar
      '';
    in
    {

      home.packages = with pkgs; [
        git
        gh
        delta
        lazygit
        gitPr
        gitC
        gitAttr
        gitUp
      ];

      programs = {
        git = {
          enable = true;
          includes = [
            {
              condition = "hasconfig:remote.*.url:git@github.nexigen.digital:**/**";
              contents.user.email = "nciechanowski@nexigen.digital";
            }
          ];
          settings.user = {
            name = "Nicholas Ciechanowski";
            email = "nicholas@ciech.anow.ski";
          };
        };
        gh = {
          enable = true;
        };
      };

    };
}
