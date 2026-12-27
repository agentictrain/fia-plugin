#!/usr/bin/env bash
# Checks that each finding of a findings file declares its kind of fix.
#   bash check-findings.sh <findings file>
# Each finding starts with "### <title>" and has "Fix kind: code|prose|none".
# A code finding also has "Shift left: <type|lint|test|runtime|none>: <the check, or the reason for none>"
# and, unless that level is none, "Fails without the change: <the command, and the failure it must show>",
# and "Prose to delete: <file:line, or none>".
# A prose finding also has "Prose reason: <judgement|nothing-executable|text-fault>: <explanation>"
# and "Code fix considered: <what, and why it fails>".
# Exit 0: prints "⚠️ <title>: <reason>" per prose finding. Exit 1: prints each missing or bad field.
# A file that holds only "none" passes with no output. The file is data: it is only read.
set -u
[ $# -eq 1 ] || { echo "usage: check-findings.sh <findings file>"; exit 1; }
if ! [ -f "$1" ] || ! [ -r "$1" ]; then echo "cannot read $1"; exit 1; fi
if [ "$(tr -d '[:space:]' < "$1")" = none ]; then exit 0; fi
awk '
  function trim(s) { sub(/^[ \t\r]+/, "", s); sub(/[ \t\r]+$/, "", s); return s }
  function val(line, key) { return trim(substr(line, length(key) + 1)) }
  function check(   name) {
    if (!n) return
    name = title == "" ? "finding " n : title
    if (title == "") err[++e] = "finding " n ": the heading has no title"
    if (!hk) { err[++e] = name ": Fix kind is missing"; return }
    if (kind != "code" && kind != "prose" && kind != "none") {
      err[++e] = name ": Fix kind must be code, prose or none: " kind; return
    }
    if (kind == "code") {
      if (!hs) err[++e] = name ": Shift left is missing"
      else if (level !~ /^(type|lint|test|runtime|none): *[^ \t]/)
        err[++e] = name ": Shift left must be type, lint, test, runtime or none, then \": <check>\": " level
      if (level !~ /^none:/ && (!hf || fails == "")) err[++e] = name ": Fails without the change is missing"
      if (!hp || todelete == "") err[++e] = name ": Prose to delete is missing"
      return
    }
    if (kind != "prose") return
    if (!hr) err[++e] = name ": Prose reason is missing"
    else if (reason !~ /^(judgement|nothing-executable|text-fault): *[^ \t]/)
      err[++e] = name ": Prose reason must be judgement, nothing-executable or text-fault, then \": <explanation>\": " reason
    else warn[++w] = "⚠️ " name ": " reason
    if (!hc || considered == "") err[++e] = name ": Code fix considered is missing"
  }
  /^### / { check(); n++; title = trim(substr($0, 5)); hk = hr = hc = hs = hf = hp = 0; kind = reason = considered = level = fails = todelete = ""; next }
  /^###[ \t]*$/ { check(); n++; title = ""; hk = hr = hc = hs = hf = hp = 0; kind = reason = considered = level = fails = todelete = ""; next }
  !n { next }
  /^Fix kind:/ && !hk { hk = 1; kind = val($0, "Fix kind:"); next }
  /^Prose reason:/ && !hr { hr = 1; reason = val($0, "Prose reason:"); next }
  /^Code fix considered:/ && !hc { hc = 1; considered = val($0, "Code fix considered:"); next }
  /^Shift left:/ && !hs { hs = 1; level = val($0, "Shift left:"); next }
  /^Fails without the change:/ && !hf { hf = 1; fails = val($0, "Fails without the change:"); next }
  /^Prose to delete:/ && !hp { hp = 1; todelete = val($0, "Prose to delete:"); next }
  END {
    check()
    if (!n) { print "no finding: each one starts with \"### <title>\""; exit 1 }
    if (e) { for (i = 1; i <= e; i++) print err[i]; exit 1 }
    for (i = 1; i <= w; i++) print warn[i]
  }
' "$1"
