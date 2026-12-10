#!/usr/bin/env bash
#
# Rewrites the links of the release notes written by release-please, from stdin to stdout.
#
# release-please links each (#N) of the commit messages to <repository URL>/issues/N, even for a pull request:
# GitHub redirects this URL to the pull request for an anonymous visitor only.
#
# Usage:
#   pull-request-links.sh numbers <repository URL>
#     prints the numbers N of the [#N](<repository URL>/issues/N) links, one per line
#   pull-request-links.sh link <repository URL> <file of pull request numbers>
#     [#N](<repository URL>/issues/N) -> [#N](<repository URL>/pull/N), for the numbers of the file (one per line)
#   pull-request-links.sh restore <repository URL>
#     [#N](<repository URL>/pull/N) -> [#N](<repository URL>/issues/N), the text written by release-please

set -euo pipefail

MODE="${1:-}"
REPOSITORY_URL="${2:-}"
if [[ -z "$REPOSITORY_URL" ]]; then
  echo "Usage: $0 numbers|link|restore <repository URL> [file of pull request numbers]" >&2
  exit 1
fi

case "$MODE" in
  numbers)
    URL="$REPOSITORY_URL" perl -ne 'while (m{\[#(\d+)\]\(\Q$ENV{URL}\E/issues/\1\)}g) { print "$1\n" }' |
      sort -un
    ;;
  link)
    NUMBERS="${3:?file of pull request numbers}"
    URL="$REPOSITORY_URL" NUMBERS="$NUMBERS" perl -pe '
      BEGIN {
        open(my $in, "<", $ENV{NUMBERS}) or die "$ENV{NUMBERS}: $!";
        while (<$in>) { chomp; $pr{$_} = 1 if /^\d+$/ }
      }
      s{\[#(\d+)\]\(\Q$ENV{URL}\E/issues/\1\)}{$pr{$1} ? "[#$1]($ENV{URL}/pull/$1)" : $&}ge'
    ;;
  restore)
    URL="$REPOSITORY_URL" perl -pe 's{\[#(\d+)\]\(\Q$ENV{URL}\E/pull/\1\)}{[#$1]($ENV{URL}/issues/$1)}g'
    ;;
  *)
    echo "Unknown mode: '$MODE' (numbers, link or restore)" >&2
    exit 1
    ;;
esac
